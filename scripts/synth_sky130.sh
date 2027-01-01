#!/usr/bin/env bash
# Maps the design to sky130_fd_sc_hd (tt corner) with Yosys. Usage: REG_OUT=0|1 bash scripts/synth.sh
# Output: results/asic/net_r<REG_OUT>.v, stat_r<REG_OUT>.txt, yosys_r<REG_OUT>.log
set -u
cd "$(dirname "$0")/.."
V=${REG_OUT:-0}; LIB=${PDK:-$HOME/pdk}/sky130_fd_sc_hd__tt_025C_1v80.lib; OUT=results/asic; mkdir -p $OUT
if grep -lq "^// @WIP" rtl/*.sv; then echo "RTL still @WIP:"; grep -l "^// @WIP" rtl/*.sv; exit 1; fi
[ -f "$LIB" ] || { echo "Missing $LIB: run 'make libs'"; exit 1; }
# Delay-driven ABC script (the default one minimizes area; see verilog-datapath-arithmetic/syn/asic/README.md).
scr=$(mktemp); trap 'rm -f "$scr"' EXIT
echo "strash; dch -f; map -D 1000; buffer; upsize -D 1000; dnsize -D 1000; stime -p" >"$scr"
# iopadmap puts a buf_4 on every output: ABC does not see the external load and would leave weak cells there.
yosys -l $OUT/yosys_r$V.log -p "
  read_liberty -lib $LIB
  read_verilog -sv $(echo rtl/*.sv)
  synth -noabc -top async_fifo -flatten
  check -assert
  select -assert-none t:*DLATCH*
  dfflibmap -liberty $LIB
  abc -D 1000 -script $scr -liberty $LIB
  opt_clean -purge
  iopadmap -bits -outpad sky130_fd_sc_hd__buf_4 A:X async_fifo
  hilomap -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
  splitnets
  opt_clean -purge
  check -assert
  tee -o $OUT/stat_r$V.txt stat -liberty $LIB
  write_verilog -noattr $OUT/net_r$V.v" >/dev/null 2>&1 || { echo "FAIL synth REG_OUT=$V (see $OUT/yosys_r$V.log)"; tail -5 $OUT/yosys_r$V.log; exit 1; }
if grep -q '\$_' $OUT/net_r$V.v; then echo "FAIL synth: unmapped cells in $OUT/net_r$V.v"; exit 1; fi
echo "PASS synth REG_OUT=$V: area=$(awk '/Chip area/{print $NF}' $OUT/stat_r$V.txt) um^2 (cells only), flops=$(grep -c 'sky130_fd_sc_hd__df' $OUT/net_r$V.v)"
