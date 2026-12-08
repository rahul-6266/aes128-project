#!/usr/bin/env bash
# Runs all eight self-checking testbenches in the Vivado simulator (XSIM) in
# batch mode. Requires the Vivado tools on PATH (source settings64.sh first;
# on Windows run the same xvlog/xelab/xsim commands from the Vivado Tcl shell).
# Usage (from the project root):  bash 04_SCRIPTS/run_xsim_regression.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RTL="$ROOT/01_RTL"; TB="$ROOT/02_TB"; LOG="$ROOT/06_SIM_LOGS/xsim"; WORK="$ROOT/build_xsim"
mkdir -p "$LOG" "$WORK"; cd "$WORK"
TESTS="tb_gf_mult tb_sbox tb_sub_bytes tb_shift_rows tb_mix_columns tb_key_expansion tb_aes_top tb_aes_serial_wrapper"
FAILED=0
for t in $TESTS; do
    xvlog "$RTL"/*.v "$TB/$t.v"             > "$LOG/${t}_xvlog.log" 2>&1 || { echo "COMPILE ERROR: $t"; FAILED=$((FAILED+1)); continue; }
    xelab -debug typical "$t" -s "${t}_sim" > "$LOG/${t}_xelab.log" 2>&1 || { echo "ELAB ERROR: $t";    FAILED=$((FAILED+1)); continue; }
    xsim "${t}_sim" -runall                 > "$LOG/$t.log" 2>&1
    if grep -q "ALL .* PASSED" "$LOG/$t.log" && ! grep -q "FAIL" "$LOG/$t.log"; then
        echo "PASS  $t"
    else
        echo "FAIL  $t   (see $LOG/$t.log)"; FAILED=$((FAILED+1))
    fi
done
if [ $FAILED -eq 0 ]; then echo "XSIM REGRESSION PASSED (8/8 testbenches)"; else echo "XSIM REGRESSION: $FAILED failed"; fi
exit $FAILED
