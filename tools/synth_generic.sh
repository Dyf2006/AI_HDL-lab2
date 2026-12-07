#!/usr/bin/env bash
set -euo pipefail
cd "${1:?usage: bash synth_generic.sh LAB_SUBDIRECTORY cpu|conv}"
case "${2:-}" in
    cpu) top=core_area; prefix='sys_defs.vh'; suffix='dse/core_area.v' ;;
    conv) top=conv_accel; prefix=''; suffix='' ;;
    *) echo 'second argument must be cpu or conv' >&2; exit 2 ;;
esac
rtl=$(awk '!/^#/ && NF {printf "%s ", $0}' dse/rtl.f)
"${YOSYS:-yosys}" -p "read_verilog -D SYNTHESIS $prefix $rtl $suffix;
    hierarchy -check -top $top; synth -top $top -flatten -noabc; check -assert; stat"
