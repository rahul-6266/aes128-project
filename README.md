# AES-128 Encryption and Decryption Core in Verilog

Synthesizable **AES-128 Encryption and Decryption Core** in Verilog-2001 targeting Basys3 (`xc7a35tcpg236-1`), complete with self-checking testbenches, an independent Python reference model, timing constraints, and Icarus Verilog / Vivado scripts.

## Folder Layout

| Folder | Contents |
| :--- | :--- |
| `01_RTL` | 12 synthesizable Verilog modules (`aes_top`, `aes_serial_wrapper`, `key_expansion`, `sbox`, `inv_sbox`, `sub_bytes`, `inv_sub_bytes`, `shift_rows`, `inv_shift_rows`, `mix_columns`, `inv_mix_columns`, `gf_mult`) |
| `02_TB` | 8 self-checking testbenches + `tb_aes_interactive` |
| `03_CONSTRAINTS` | `aes_basys3_timing.xdc` — 100 MHz clock constraint |
| `04_SCRIPTS` | Icarus Verilog & Vivado XSIM regression scripts, Vivado synthesis/project Tcl |
| `05_PYTHON_MODEL` | `aes_reference.py` — independent AES-128 reference model and cross-check |

## Quick Start

```bash
# 1. Run all 8 self-checking Verilog testbenches with Icarus Verilog
bash 04_SCRIPTS/run_iverilog_regression.sh

# 2. Run the Python AES-128 reference model
python3 05_PYTHON_MODEL/aes_reference.py --trace
```

## FIPS-197 Test Vector

| Field | Value |
| :--- | :--- |
| Plaintext | `00112233445566778899aabbccddeeff` |
| Key | `000102030405060708090a0b0c0d0e0f` |
| Ciphertext | `69c4e0d86a7b0430d8cdb78070b4c55a` |

## License

MIT
