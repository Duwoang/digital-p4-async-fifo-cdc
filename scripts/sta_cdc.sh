#!/usr/bin/env bash
# Dual-clock OpenSTA across 3 sky130_fd_sc_hd corners.
# Usage: WR=10 RD=20 bash scripts/sta_cdc.sh
# Output: results/asic/sta_<corner>.log
set -u
cd "$(dirname "$0")/.."
OUT=results/asic
PDK=${PDK:-$HOME/pdk}
export WR=${WR:-10} RD=${RD:-20}
[ -f "$OUT/net_r0.v" ] || { echo "Missing $OUT/net_r0.v: run 'make synth_sky130'"; exit 1; }
command -v sta >/dev/null || { echo "OpenSTA (sta) not found"; exit 1; }
for c in ss_n40C_1v40 tt_025C_1v80 ff_n40C_1v95; do
  LIB="$PDK/sky130_fd_sc_hd__$c.lib"
  [ -f "$LIB" ] || { echo "Missing $LIB: run 'make libs'"; exit 1; }
  LIB="$LIB" NET="$OUT/net_r0.v" sta -exit scripts/sta_cdc.tcl >"$OUT/sta_$c.log" 2>&1
  echo "== $c (WR=$WR, RD=$RD) =="
  grep -E "^GROUP|slack|No paths" "$OUT/sta_$c.log"
done
