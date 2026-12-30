#!/usr/bin/env bash
# Synthesis sanity check with Yosys (generic cells): no latch, no multiple driver. Not an area or timing result.
set -u
cd "$(dirname "$0")/.."
if grep -lq "^// @WIP" rtl/*.sv; then echo "RTL still @WIP:"; grep -l "^// @WIP" rtl/*.sv; exit 1; fi
log=results/yosys_synth.log; mkdir -p results
if yosys -p "read_verilog -sv $(echo rtl/*.sv); synth -top async_fifo -flatten; check -assert; select -assert-none t:*DLATCH*; stat" >"$log" 2>&1; then
  echo "PASS synth: no latch, no undriven/multi-driven net (see $log)"
else
  echo "FAIL synth (see $log)"; tail -5 "$log"; exit 1
fi
