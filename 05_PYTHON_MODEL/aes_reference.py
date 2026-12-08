#!/usr/bin/env python3
"""
AES-128 reference model and RTL cross-check for the
"Design and Verification of an AES-128 Encryption and Decryption Core in Verilog" project.

What this script does (all checks are self-checking and print PASS/FAIL):
  1. GF(2^8) multiplication (FIPS-197 Sec. 4.2 worked example {57}.{13} = {fe}).
  2. Derives the S-box from first principles (multiplicative inverse in GF(2^8)
     followed by the FIPS-197 affine transform) and the inverse S-box from it.
  3. Parses rtl/sbox.v and rtl/inv_sbox.v and compares ALL 256 entries of each
     against the derived tables.
  4. Forward key expansion and the inverse (backward) recurrence used by
     key_expansion.v, checked against the FIPS-197 AES-128 key schedule.
  5. Full cipher / inverse cipher against both standard example vectors
     (FIPS-197 (2001) Appendix B and Appendix C.1).
  6. Round-1 intermediate values used by the module testbenches.
  7. A cycle-accurate model of the aes_top.v FSM (same state sequence, same
     key_expansion direction/round_num control) that reproduces the RTL-derived
     latency of 43 cycles (encrypt) and 53 cycles (decrypt).

Usage:
    python3 aes_reference.py            # run every check
    python3 aes_reference.py --trace    # also print the round-by-round state trace

Only the Python standard library is used.
"""
import os
import re
import sys

# --------------------------------------------------------------------------
# GF(2^8) arithmetic, reduction polynomial x^8 + x^4 + x^3 + x + 1 (0x11B)
# --------------------------------------------------------------------------
def xtime(a):
    a <<= 1
    return (a ^ 0x11B) & 0xFF if a & 0x100 else a


def gf_mul(a, b):
    """Shift-and-add multiplication, identical in structure to gf_mult.v."""
    p = 0
    for _ in range(8):
        if b & 1:
            p ^= a
        a = xtime(a)
        b >>= 1
    return p


def gf_inv(a):
    """Multiplicative inverse (0 maps to 0, as in FIPS-197)."""
    if a == 0:
        return 0
    # a^254 = a^-1 in GF(2^8)
    result, base, e = 1, a, 254
    while e:
        if e & 1:
            result = gf_mul(result, base)
        base = gf_mul(base, base)
        e >>= 1
    return result


def derive_sbox():
    sbox = []
    for x in range(256):
        b = gf_inv(x)
        s = 0
        for i in range(8):
            bit = ((b >> i) ^ (b >> ((i + 4) % 8)) ^ (b >> ((i + 5) % 8))
                   ^ (b >> ((i + 6) % 8)) ^ (b >> ((i + 7) % 8)) ^ (0x63 >> i)) & 1
            s |= bit << i
        sbox.append(s)
    inv = [0] * 256
    for x, s in enumerate(sbox):
        inv[s] = x
    return sbox, inv


SBOX, INV_SBOX = derive_sbox()
RCON = [0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1B, 0x36]

# --------------------------------------------------------------------------
# State helpers. The 128-bit block is held as an int with in0 as the most
# significant byte, exactly as in the RTL (byte i = state[127-8i -: 8]).
# --------------------------------------------------------------------------
def to_bytes(x):
    return list(x.to_bytes(16, "big"))


def from_bytes(b):
    return int.from_bytes(bytes(b), "big")


def sub_bytes(x, inv=False):
    t = INV_SBOX if inv else SBOX
    return from_bytes([t[v] for v in to_bytes(x)])


# Same permutations as shift_rows.v / inv_shift_rows.v
SHIFT_ORDER = [0, 5, 10, 15, 4, 9, 14, 3, 8, 13, 2, 7, 12, 1, 6, 11]
INV_SHIFT_ORDER = [0, 13, 10, 7, 4, 1, 14, 11, 8, 5, 2, 15, 12, 9, 6, 3]


def shift_rows(x, inv=False):
    s = to_bytes(x)
    order = INV_SHIFT_ORDER if inv else SHIFT_ORDER
    return from_bytes([s[i] for i in order])


def mix_columns(x, inv=False):
    m = ([[0x0E, 0x0B, 0x0D, 0x09], [0x09, 0x0E, 0x0B, 0x0D],
          [0x0D, 0x09, 0x0E, 0x0B], [0x0B, 0x0D, 0x09, 0x0E]] if inv else
         [[0x02, 0x03, 0x01, 0x01], [0x01, 0x02, 0x03, 0x01],
          [0x01, 0x01, 0x02, 0x03], [0x03, 0x01, 0x01, 0x02]])
    s = to_bytes(x)
    out = []
    for c in range(4):
        col = s[4 * c:4 * c + 4]
        for r in range(4):
            v = 0
            for k in range(4):
                v ^= gf_mul(m[r][k], col[k])
            out.append(v)
    return from_bytes(out)


# --------------------------------------------------------------------------
# Key expansion: one round step, both directions (mirrors key_expansion.v)
# --------------------------------------------------------------------------
def _words(k):
    return [(k >> (96 - 32 * i)) & 0xFFFFFFFF for i in range(4)]


def _join(w):
    return (w[0] << 96) | (w[1] << 64) | (w[2] << 32) | w[3]


def _g(word, rnd):
    rot = ((word << 8) | (word >> 24)) & 0xFFFFFFFF          # RotWord
    sub = 0
    for i in range(4):                                       # SubWord
        sub |= SBOX[(rot >> (24 - 8 * i)) & 0xFF] << (24 - 8 * i)
    return sub ^ (RCON[rnd] << 24)                           # Rcon on MSB


def key_step(key, rnd, backward=False):
    w0, w1, w2, w3 = _words(key)
    if not backward:                       # equation (3.3)
        v0 = w0 ^ _g(w3, rnd)
        v1 = w1 ^ v0
        v2 = w2 ^ v1
        v3 = w3 ^ v2
    else:                                  # equation (3.4): v3 first, then g(v3)
        v3 = w3 ^ w2
        v2 = w2 ^ w1
        v1 = w1 ^ w0
        v0 = w0 ^ _g(v3, rnd)
    return _join([v0, v1, v2, v3])


def key_schedule(key):
    keys = [key]
    for r in range(1, 11):
        keys.append(key_step(keys[-1], r))
    return keys


def key_schedule_reference(key):
    """Second, independent formulation: the textbook 44-word loop of FIPS-197 Sec. 5.2."""
    w = _words(key)
    for i in range(4, 44):
        t = w[i - 1]
        if i % 4 == 0:
            t = _g(t, i // 4)
        w.append(w[i - 4] ^ t)
    return [_join(w[4 * j:4 * j + 4]) for j in range(11)]


# --------------------------------------------------------------------------
# Cipher and straightforward inverse cipher (FIPS-197 Sec. 5.1 / 5.3)
# --------------------------------------------------------------------------
def encrypt(pt, key, trace=None):
    ks = key_schedule(key)
    s = pt ^ ks[0]
    if trace is not None:
        trace.append(("input", 0, pt))
        trace.append(("start", 1, s))
    for r in range(1, 11):
        s = sub_bytes(s)
        s = shift_rows(s)
        if r != 10:
            s = mix_columns(s)
        s ^= ks[r]
        if trace is not None:
            trace.append(("start", r + 1, s) if r < 10 else ("output", 10, s))
    return s


def decrypt(ct, key):
    ks = key_schedule(key)
    s = ct ^ ks[10]
    for r in range(9, -1, -1):
        s = shift_rows(s, inv=True)
        s = sub_bytes(s, inv=True)
        s ^= ks[r]
        if r != 0:
            s = mix_columns(s, inv=True)
    return s


# --------------------------------------------------------------------------
# Cycle-accurate model of aes_top.v (same states and same control decisions)
# --------------------------------------------------------------------------
S_IDLE, S_KEYPRE, S_INITKEY, S_STEP1, S_STEP2, S_STEP3, S_STEP4, S_DONE = range(8)


def aes_top_model(data_in, key_in, mode):
    """Returns (data_out, cycles). cycles counts the S_IDLE cycle in which start
    is sampled up to and including the S_DONE cycle in which done is set."""
    st = S_IDLE
    state = key = rc = pc = 0
    cycles = 0
    while True:
        cycles += 1
        if st == S_IDLE:
            state, key, rc, pc = data_in, key_in, 0, 0
            st = S_KEYPRE if mode else S_INITKEY
        elif st == S_KEYPRE:
            key = key_step(key, pc + 1)                       # forward
            if pc == 9:
                st = S_INITKEY
            else:
                pc += 1
        elif st == S_INITKEY:
            state ^= key
            rc = 10 if mode else 0
            st = S_STEP1
        elif st == S_STEP1:
            state = shift_rows(state, inv=True) if mode else sub_bytes(state)
            st = S_STEP2
        elif st == S_STEP2:
            if not mode:
                state = shift_rows(state)
            else:
                state = sub_bytes(state, inv=True)
                key = key_step(key, rc, backward=True)       # K[rc] -> K[rc-1]
                rc -= 1
            st = S_STEP3
        elif st == S_STEP3:
            if not mode:
                state = state if rc == 9 else mix_columns(state)
                key = key_step(key, rc + 1)                  # K[rc] -> K[rc+1]
                rc += 1
            else:
                state ^= key
            st = S_STEP4
        elif st == S_STEP4:
            if not mode:
                state ^= key
                st = S_DONE if rc == 10 else S_STEP1
            else:
                state = state if rc == 0 else mix_columns(state, inv=True)
                st = S_DONE if rc == 0 else S_STEP1
        elif st == S_DONE:
            return state, cycles


# --------------------------------------------------------------------------
# RTL table parser
# --------------------------------------------------------------------------
def parse_case_table(path):
    table = {}
    with open(path) as f:
        for m in re.finditer(r"8'h([0-9a-fA-F]{2})\s*:\s*out\s*=\s*8'h([0-9a-fA-F]{2})", f.read()):
            table[int(m.group(1), 16)] = int(m.group(2), 16)
    return [table.get(i) for i in range(256)]


# --------------------------------------------------------------------------
# Checks
# --------------------------------------------------------------------------
FAILS = 0


def check(name, got, exp):
    global FAILS
    ok = got == exp
    if not ok:
        FAILS += 1
    fmt = (lambda v: "%032x" % v) if isinstance(exp, int) and exp > 0xFFFF else str
    print("%s: %s%s" % ("PASS" if ok else "FAIL", name,
                         "" if ok else "  got=%s expected=%s" % (fmt(got), fmt(exp))))


NIST_C1_KEY = 0x000102030405060708090A0B0C0D0E0F
NIST_C1_PT = 0x00112233445566778899AABBCCDDEEFF
NIST_C1_CT = 0x69C4E0D86A7B0430D8CDB78070B4C55A
APPB_KEY = 0x2B7E151628AED2A6ABF7158809CF4F3C
APPB_PT = 0x3243F6A8885A308D313198A2E0370734
APPB_CT = 0x3925841D02DC09FBDC118597196A0B32
C1_ROUND_KEYS = [
    0x000102030405060708090A0B0C0D0E0F, 0xD6AA74FDD2AF72FADAA678F1D6AB76FE,
    0xB692CF0B643DBDF1BE9BC5006830B3FE, 0xB6FF744ED2C2C9BF6C590CBF0469BF41,
    0x47F7F7BC95353E03F96C32BCFD058DFD, 0x3CAAA3E8A99F9DEB50F3AF57ADF622AA,
    0x5E390F7DF7A69296A7553DC10AA31F6B, 0x14F9701AE35FE28C440ADF4D4EA9C026,
    0x47438735A41C65B9E016BAF4AEBF7AD2, 0x549932D1F08557681093ED9CBE2C974E,
    0x13111D7FE3944A17F307A78B4D2B30C5,
]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    rtl = os.path.normpath(os.path.join(here, "..", "01_RTL"))
    if not os.path.isdir(rtl):
        rtl = os.path.normpath(os.path.join(here, "..", "rtl"))

    print("== GF(2^8) multiplier ==")
    check("{57}.{13} = {fe} (FIPS-197 Sec. 4.2)", gf_mul(0x57, 0x13), 0xFE)
    check("xtime({57}) = {ae}", gf_mul(0x57, 0x02), 0xAE)

    print("\n== S-box derived from GF inverse + affine transform ==")
    check("SBOX[0x00] = 0x63", SBOX[0x00], 0x63)
    check("SBOX[0x53] = 0xed (FIPS-197 Sec. 5.1.1 example)", SBOX[0x53], 0xED)
    check("INV_SBOX is the inverse of SBOX (256 values)",
          all(INV_SBOX[SBOX[i]] == i for i in range(256)), True)
    for name, ref in (("sbox.v", SBOX), ("inv_sbox.v", INV_SBOX)):
        p = os.path.join(rtl, name)
        if os.path.exists(p):
            tab = parse_case_table(p)
            bad = [i for i in range(256) if tab[i] != ref[i]]
            check("%s matches the derived table in all 256 entries" % name, bad, [])
        else:
            print("SKIP: %s not found at %s" % (name, p))

    print("\n== Key expansion (FIPS-197 AES-128 key schedule) ==")
    ks = key_schedule(NIST_C1_KEY)
    check("two independent key-schedule formulations agree",
          ks, key_schedule_reference(NIST_C1_KEY))
    for r in range(1, 11):
        check("forward  K%-2d" % r, ks[r], C1_ROUND_KEYS[r])
    k = C1_ROUND_KEYS[10]
    for r in range(10, 0, -1):
        k = key_step(k, r, backward=True)
        check("backward K%-2d -> K%-2d" % (r, r - 1), k, C1_ROUND_KEYS[r - 1])

    print("\n== Round-1 intermediate values (FIPS-197 (2001) Appendix B) ==")
    s0 = APPB_PT ^ APPB_KEY
    check("start of round 1", s0, 0x193DE3BEA0F4E22B9AC68D2AE9F84808)
    s1 = sub_bytes(s0)
    check("after SubBytes", s1, 0xD42711AEE0BF98F1B8B45DE51E415230)
    s2 = shift_rows(s1)
    check("after ShiftRows", s2, 0xD4BF5D30E0B452AEB84111F11E2798E5)
    s3 = mix_columns(s2)
    check("after MixColumns", s3, 0x046681E5E0CB199A48F8D37A2806264C)
    check("InvMixColumns(MixColumns(x)) = x", mix_columns(s3, inv=True), s2)
    check("InvShiftRows(ShiftRows(x)) = x", shift_rows(s2, inv=True), s1)

    print("\n== Full cipher ==")
    check("Appendix B  encrypt", encrypt(APPB_PT, APPB_KEY), APPB_CT)
    check("Appendix B  decrypt", decrypt(APPB_CT, APPB_KEY), APPB_PT)
    check("Appendix C.1 encrypt", encrypt(NIST_C1_PT, NIST_C1_KEY), NIST_C1_CT)
    check("Appendix C.1 decrypt", decrypt(NIST_C1_CT, NIST_C1_KEY), NIST_C1_PT)

    print("\n== Cycle-accurate aes_top.v FSM model ==")
    out, cyc = aes_top_model(NIST_C1_PT, NIST_C1_KEY, 0)
    check("FSM model encrypt output", out, NIST_C1_CT)
    check("FSM model encrypt latency = 43 cycles", cyc, 43)
    out, cyc = aes_top_model(NIST_C1_CT, NIST_C1_KEY, 1)
    check("FSM model decrypt output", out, NIST_C1_PT)
    check("FSM model decrypt latency = 53 cycles", cyc, 53)
    out, _ = aes_top_model(APPB_PT, APPB_KEY, 0)
    check("FSM model encrypt, Appendix B vector", out, APPB_CT)
    out, _ = aes_top_model(APPB_CT, APPB_KEY, 1)
    check("FSM model decrypt, Appendix B vector", out, APPB_PT)

    if "--trace" in sys.argv:
        print("\n== Round-by-round trace, Appendix C.1 vector ==")
        tr = []
        encrypt(NIST_C1_PT, NIST_C1_KEY, trace=tr)
        for kind, r, v in tr:
            label = {"input": "input block       ",
                     "start": "start of round %-2d" % r,
                     "output": "output (round 10)"}[kind]
            print("  %s : %032x" % (label, v))
        print("\n== Round keys ==")
        for r, kk in enumerate(ks):
            print("  K%-2d : %032x" % (r, kk))

    print("\n=== %s ===" % ("ALL PYTHON REFERENCE CHECKS PASSED" if FAILS == 0
                            else "%d CHECK(S) FAILED" % FAILS))
    return 0 if FAILS == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
