#!/usr/bin/env bash
# Verilator -Wall on each RTL module (submodules are found through -y rtl). Modules marked "// @WIP" are skipped.
set -u
cd "$(dirname "$0")/.."
mkdir -p results
log=results/lint.log; verilator --version >"$log"
pass=0; fail=0; skip=0
for f in rtl/*.sv; do
  m=$(basename "$f" .sv)
  if grep -q "^// @WIP" "$f"; then echo "SKIP lint $m  (@WIP)" | tee -a "$log"; skip=$((skip+1)); continue; fi
  if verilator --lint-only -Wall -y rtl --top-module "$m" "$f" >>"$log" 2>&1; then
    echo "PASS lint $m" | tee -a "$log"; pass=$((pass+1))
  else
    echo "FAIL lint $m  (see $log)" | tee -a "$log"; fail=$((fail+1))
  fi
done
echo "== lint: $pass pass, $fail fail, $skip skip ==" | tee -a "$log"
[ "$fail" -eq 0 ]
