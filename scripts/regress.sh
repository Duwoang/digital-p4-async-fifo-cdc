#!/usr/bin/env bash
# Runs every tb/tb_*.sv, then lint. A testbench PASSES only when the simulation exits with status 0,
# its log contains "ALL PASS", and the log has no line starting with "FAIL".
# A testbench that still has a line starting with "// @WIP" is reported as SKIP, never as PASS.
# Logs: results/<tb>.log (committed as evidence for the PASS entries in STATUS.md).
set -u
cd "$(dirname "$0")/.."
mkdir -p results
pass=0; fail=0; skip=0
for tb in tb/tb_*.sv; do
  t=$(basename "$tb" .sv)
  if grep -q "^// @WIP" "$tb"; then echo "SKIP $t  (@WIP)"; skip=$((skip+1)); continue; fi
  log="results/$t.log"
  make -s --no-print-directory sim T="$t" >"$log" 2>&1
  rc=$?
  if [ "$rc" -eq 0 ] && grep -q "ALL PASS" "$log" && ! grep -q "^FAIL" "$log"; then
    echo "PASS $t"; pass=$((pass+1))
  else
    echo "FAIL $t  (exit=$rc, see $log)"; fail=$((fail+1))
  fi
done
echo "== $pass pass, $fail fail, $skip skip =="
bash scripts/lint.sh; lrc=$?
if [ $((pass+fail)) -eq 0 ]; then echo "NO TESTS RUN: every testbench is still @WIP"; exit 1; fi
[ "$fail" -eq 0 ] && [ "$lrc" -eq 0 ]
