#!/usr/bin/env bash
# CDC experiment: tb_cdc_skew on 2 designs x several skews, N seeds each. Usage: bash scripts/cdc_exp.sh [N]
#   pointer: gray = the real design, binary = GRAY=0, wrong on purpose
#   skew_ps: 0 = ordinary RTL simulation (rtl/ptr_sync.sv), > 0 = random delay per pointer bit (tb/cdc/ptr_sync.sv)
# Every run must print   RESULT pointer_errors=<n> data_errors=<n> words=<n>
# Table: number of seeds without any error of each kind. Failures are the expected outcome of some rows, so this script
# reports; it does not pass or fail. Log: results/cdc_exp.log
set -u
cd "$(dirname "$0")/.."
n=${1:-50}; T=tb_cdc_skew; log=results/cdc_exp.log; mkdir -p results
grep -q "^// @WIP" tb/$T.sv && { echo "$T is still @WIP"; exit 1; }
echo "$T, $n seeds per row" >"$log"
printf "%-8s %8s %15s %12s %10s\n" pointer skew_ps "pointer check" "data check" words | tee -a "$log"
for g in 1 0; do for s in ${SKEWS:-0 1000 3000 6000 9000 12000 15000 20000}; do
  b=$HOME/.cache/p4-build/exp_g${g}_s$s
  make -s --no-print-directory build T=$T GRAY=$g SKEW_PS=$s BLD="$b" || exit 1
  po=0; da=0; words=0
  for k in $(seq 1 "$n"); do
    r=$("$b/V$T" +verilator+seed+"$k" 2>/dev/null | grep -m1 '^RESULT') || { echo "seed $k: no RESULT line"; exit 1; }
    read -r p d w < <(sed -E 's/[^0-9]+/ /g' <<<"$r")
    [ "$p" = 0 ] && po=$((po+1)); [ "$d" = 0 ] && da=$((da+1)); words=$((words+w))
  done 2>/dev/null
  printf "%-8s %8s %15s %12s %10s\n" "$([ $g = 1 ] && echo gray || echo binary)" "$s" "$po/$n ok" "$da/$n ok" "$words" | tee -a "$log"
done; done
