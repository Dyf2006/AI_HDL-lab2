#!/usr/bin/env bash
# Run the course flow on one already configured overlay.
set -euo pipefail

work=$(realpath "${1:?usage: bash xlab_measure.sh WORK_TREE OUTPUT_DIR cpu|conv NAME [vcs|xrun]}")
output=$(realpath -m "${2:?output directory}")
kind=${3:?cpu or conv}
name=${4:?configuration name}
sim=${5:-vcs}
[[ $name =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$ ]]
[[ $sim == vcs || $sim == xrun ]]
case "$kind" in
    cpu) cd "$work/lab2_1" ;;
    conv) cd "$work/lab2_2" ;;
    *) echo 'Expected cpu or conv' >&2; exit 2 ;;
esac
command -v "$sim" >/dev/null
command -v genus >/dev/null
# A unique archive prevents a rerun from overwriting any previous evidence.
mkdir -p "$output"
archive=$(mktemp -d "$output/$name.XXXXXX")
echo "Archive: $archive"

if [[ $kind == cpu ]]; then
    make test "SIM=$sim" "NAME=$name" | tee "$archive/functional.log"
    summary=$(sed -n 's/^Summary: //p' "$archive/functional.log")
    test -f "$summary"
    cp "$summary" "$archive/simulation_summary.json"
    cp "$(dirname "$summary")/cases.csv" "$archive/cases.csv"
    make dse "SIM_SUMMARY=$summary" "DSE_ARGS=--name $name" 2>&1 | tee "$archive/dse.log"
else
    make "$sim" | tee "$archive/functional.log"
    cp "build/$sim/sim.log" "$archive/sim.log"
    sha256sum src/conv_accel.v > "$archive/rtl.sha256"
    grep -E '^\[FRAME\] (C09 frame 1|C10 frame [12]):' "$archive/sim.log" > "$archive/benchmark.log"
    make dse "DSE_ARGS=--name $name" 2>&1 | tee "$archive/dse.log"
fi

run=$(sed -n 's/^Run directory: //p' "$archive/dse.log" | head -n 1)
test -d "$run"
for file in summary.json summary.csv run_manifest.json area.rpt timing.rpt; do
    cp "$run/$file" "$archive/$file"
done
