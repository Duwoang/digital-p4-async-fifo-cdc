#!/usr/bin/env bash
# Structural CDC check: synthesizes async_fifo to 1-bit flip-flops and lists every path from one clock to the other.
# Usage: bash scripts/cdc_check.sh [rtl directory]       Log: results/cdc_check.log (or $CDC_LOG)
set -u
cd "$(dirname "$0")/.."
dir=${1:-rtl}; W=$HOME/.cache/p4-build/cdc; mkdir -p "$W" results
if grep -lq "^// @WIP" "$dir"/*.sv; then echo "RTL still @WIP:"; grep -l "^// @WIP" "$dir"/*.sv; exit 1; fi
yosys -q -p "read_verilog -sv $(echo "$dir"/*.sv); synth -top async_fifo -flatten -noabc; write_json $W/net.json" >"$W/yosys.log" 2>&1 \
  || { echo "FAIL yosys (see $W/yosys.log)"; exit 1; }
python3 scripts/cdc_check.py "$W/net.json" async_fifo | tee "${CDC_LOG:-results/cdc_check.log}"
exit "${PIPESTATUS[0]}"
