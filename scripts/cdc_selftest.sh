#!/usr/bin/env bash
# Self-test of cdc_check: injects one CDC fault at a time into a copy of rtl/ and expects BAD > 0. "0 BAD" on the real
# design means something only if the checker is able to say BAD. The last case is a known blind spot: binary pointers have
# a correct structure, so the checker must accept them (they are found by cdc_exp and the assertions instead).
# Usage: bash scripts/cdc_selftest.sh       Log: results/cdc_selftest.log
set -u
cd "$(dirname "$0")/.."
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
log=results/cdc_selftest.log; mkdir -p results; : >"$log"; ok=0; n=0
try() {  # try <name> <file> <sed expression> <expected: BAD|CLEAN>
  local bad got
  n=$((n+1)); rm -rf "$W/rtl"; cp -r rtl "$W/rtl"; sed -i -E "$3" "$W/rtl/$2"
  if cmp -s "rtl/$2" "$W/rtl/$2"; then echo "[BROKEN]  $1: the pattern matches nothing" | tee -a "$log"; return; fi
  CDC_LOG="$W/log" bash scripts/cdc_check.sh "$W/rtl" >/dev/null 2>&1
  bad=$(sed -nE 's/^== .* ([0-9]+) BAD ==$/\1/p' "$W/log" 2>/dev/null)
  if [ -z "$bad" ]; then echo "[BROKEN]  $1: the design does not synthesize" | tee -a "$log"; return; fi
  [ "$bad" -gt 0 ] && got=BAD || got=CLEAN
  if [ $got = "$4" ]; then ok=$((ok+1)); echo "[OK]      $1: $bad BAD, expected $4" | tee -a "$log"
  else echo "[MISSED]  $1: $bad BAD, expected $4" | tee -a "$log"; fi
}
try pointer_through_logic      async_fifo.sv 's/\.d\(wptr\)/.d(wptr ^ {(AW+1){wr_ok}})/'       BAD
try one_ff_pointer_sync        ptr_sync.sv   's/assign q = ff2;/assign q = ff1;/'              BAD
try logic_between_sync_stages  ptr_sync.sv   's/ff2 <= ff1;/ff2 <= ff1 \& ~ff2;/'              BAD
try raw_reset_in_both_domains  reset_sync.sv 's/assign rst_n = ff2;/assign rst_n = arst_n;/'   BAD
try one_ff_reset_sync          reset_sync.sv 's/assign rst_n = ff2;/assign rst_n = ff1;/'      BAD
try reset_of_the_other_domain  async_fifo.sv 's/\.rst_n +\(rd_rst_n\)/.rst_n (wr_rst_n)/'      BAD
try blind_spot_binary_pointers async_fifo.sv 's/GRAY +=  ?1/GRAY = 0/;s/GRAY  = 1/GRAY = 0/'   CLEAN
echo "== $ok/$n cases as expected ==" | tee -a "$log"
[ $ok -eq $n ]
