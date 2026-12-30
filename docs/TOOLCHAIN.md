# Toolchain

- OS: Windows 11 Pro, WSL2 Ubuntu 24.04
- Verilator: `5.020 2024-01-01 rev (Debian 5.020-1)`
- Yosys: `0.33`, for `make synth` and `make cdc_check`
- Python 3 (standard library only), GNU Make: `4.3`
- CI: GitHub Actions `ubuntu-24.04`, Verilator from apt; regression and lint only

Verilator 5.020 notes for this repository:

- `--assert` is needed, otherwise assertions are skipped silently (already set in the `Makefile`).
- `default disable iff` and `##1` are not supported in properties; `$onehot0`, `$past`, `|=>` work.
- `#($urandom_range(a, b))` does not compile; put the value in an `int` first.
- Verilator is a two-state simulator: it never shows `X`, and no RTL simulator shows metastability.
