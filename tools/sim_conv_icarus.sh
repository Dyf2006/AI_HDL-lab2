#!/usr/bin/env bash
set -euo pipefail

cd "${1:?usage: bash sim_conv_icarus.sh LAB2_2 [vvp plusargs]}"
shift
mkdir -p build/iverilog
compiler=("${IVERILOG:-iverilog}")
if [[ -n ${IVERILOG_BASE:-} ]]; then
    compiler+=(-B "$IVERILOG_BASE")
fi
"${compiler[@]}" -g2012 -s conv_accel_tb -o build/iverilog/conv.vvp -f run/conv.f \
    2>&1 | tee build/iverilog/compile.log
"${VVP:-vvp}" build/iverilog/conv.vvp "$@" | tee build/iverilog/sim.log
if [[ $# -eq 0 ]]; then
    grep -Fxq 'ALL TEST CASES PASSED (10/10)' build/iverilog/sim.log
fi
