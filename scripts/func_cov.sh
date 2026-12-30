#!/usr/bin/env bash
# Functional coverage: runs every finished testbench with --coverage-user and reports how often each
# `cover property` in sva/ was hit. Exit status is 1 when any cover point was never hit.
set -u
cd "$(dirname "$0")/.."
ROOT=$PWD; mkdir -p results; dats=()
for tb in tb/tb_*.sv; do
  t=$(basename "$tb" .sv)
  grep -q "^// @WIP" "$tb" && { echo "SKIP $t  (@WIP)"; continue; }
  w=$HOME/.cache/p4-build/cov_$t; rm -rf "$w"; mkdir -p "$w"
  sed "s/@TOP@/V$t/g" scripts/cov_main.cpp.in >"$w/main.cpp"
  verilator --cc --exe --build --timing --assert --coverage-user -j 0 -Icommon -Wno-TIMESCALEMOD \
    --Mdir "$w/obj" --top-module "$t" rtl/*.sv sva/*.sv "$tb" "$w/main.cpp" >"$w/build.log" 2>&1 \
    || { echo "BUILD ERROR $t"; tail -5 "$w/build.log"; exit 1; }
  (cd "$w" && "./obj/V$t" +verilator+seed+1 >sim.log 2>&1) || { echo "FAIL $t (see $w/sim.log)"; exit 1; }
  dats+=("$w/coverage.dat")
done
[ ${#dats[@]} -gt 0 ] || { echo "NO TESTS RUN: every testbench is still @WIP"; exit 1; }
python3 scripts/func_cov.py "${dats[@]}" | tee "$ROOT/results/func_cov.log"
exit "${PIPESTATUS[0]}"
