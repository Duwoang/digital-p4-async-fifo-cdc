#!/usr/bin/env bash
# Runs one testbench with seeds 1..N. Usage: bash scripts/seeds.sh <tb> <N>
set -u
cd "$(dirname "$0")/.."
t=${1:?usage: seeds.sh <tb> <N>}; n=${2:-20}
grep -q "^// @WIP" "tb/$t.sv" && { echo "$t is still @WIP"; exit 1; }
log="results/${t}__seeds.log"; : >"$log"; ok=0; bad=""
for s in $(seq 1 "$n"); do
  if out=$(make -s --no-print-directory sim T="$t" SEED="$s" 2>&1) && grep -q "ALL PASS" <<<"$out" && ! grep -q "^FAIL" <<<"$out"; then
    echo "PASS seed=$s" >>"$log"; ok=$((ok+1))
  else
    { echo "FAIL seed=$s"; grep -E "^FAIL|%Error|%Fatal" <<<"$out" | head -5; } >>"$log"; bad="$bad $s"
  fi
done
echo "== $t: $ok/$n seeds pass${bad:+, failing seeds:$bad} ==" | tee -a "$log"
[ -z "$bad" ]
