#!/usr/bin/env bash
# Downloads the three sky130_fd_sc_hd corners used by this project to $PDK (default ~/pdk) and checks their SHA-256.
# Source: The-OpenROAD-Project/OpenROAD, test/sky130hd (SkyWater PDK, Apache-2.0). The files are never committed here.
set -eu
PDK=${PDK:-$HOME/pdk}; mkdir -p "$PDK"; cd "$PDK"
base=https://raw.githubusercontent.com/The-OpenROAD-Project
get() {  # get <file> <url> <sha256>
  if [ -f "$1" ] && echo "$3  $1" | sha256sum -c --status; then echo "OK   $1 (already there)"; return; fi
  curl -fL --progress-bar -o "$1" "$2"
  echo "$3  $1" | sha256sum -c --status && echo "OK   $1" || { echo "FAIL $1: checksum differs, the source file changed"; exit 1; }
}
get sky130_fd_sc_hd__tt_025C_1v80.lib "$base/OpenROAD-flow-scripts/4d6cab2e7afe6b3eeb96b0dc625e405772aa4a92/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib" ec0e1067a35c8bf20b11e58d1e8ac53326067e4dac84a125cc1b917a3518d0d9
get sky130_fd_sc_hd__ss_n40C_1v40.lib "$base/OpenROAD/954b443ed09cf8fa8f0caff09bb8aa7545e26a38/test/sky130hd/sky130_fd_sc_hd__ss_n40C_1v40.lib" bbc8d07174ef50a2734607df0ea0d1c64236f32d2e0bd4cb55a3a4640204ff46
get sky130_fd_sc_hd__ff_n40C_1v95.lib "$base/OpenROAD/954b443ed09cf8fa8f0caff09bb8aa7545e26a38/test/sky130hd/sky130_fd_sc_hd__ff_n40C_1v95.lib" 3924c861014075fd5bcd9807317a895bf39419a86213154e02818d0d629f9336
