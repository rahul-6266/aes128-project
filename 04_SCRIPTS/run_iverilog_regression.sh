#!/usr/bin/env bash
# Runs all eight self-checking testbenches with Icarus Verilog (iverilog/vvp)
# and writes one log per testbench to 06_SIM_LOGS/.
# Usage (from the project root):  bash 04_SCRIPTS/run_iverilog_regression.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RTL="$ROOT/01_RTL"; TB="$ROOT/02_TB"; LOG="$ROOT/06_SIM_LOGS"; BUILD="$ROOT/build_iverilog"
mkdir -p "$LOG" "$BUILD"
TESTS="tb_gf_mult tb_sbox tb_sub_bytes tb_shift_rows tb_mix_columns tb_key_expansion tb_aes_top tb_aes_serial_wrapper"
FAILED=0
for t in $TESTS; do
    iverilog -g2005 -o "$BUILD/$t.vvp" "$TB/$t.v" "$RTL"/*.v || { echo "COMPILE ERROR: $t"; FAILED=$((FAILED+1)); continue; }
    vvp -n "$BUILD/$t.vvp" > "$LOG/$t.log" 2>&1
    if grep -q "ALL .* PASSED" "$LOG/$t.log" && ! grep -q "FAIL" "$LOG/$t.log"; then
        echo "PASS  $t"
    else
        echo "FAIL  $t   (see $LOG/$t.log)"; FAILED=$((FAILED+1))
    fi
done
echo "-----------------------------------------"
if [ $FAILED -eq 0 ]; then echo "REGRESSION PASSED (8/8 testbenches)"; else echo "REGRESSION: $FAILED testbench(es) failed"; fi
exit $FAILED
