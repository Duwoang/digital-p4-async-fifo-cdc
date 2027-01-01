# STATUS: Asynchronous FIFO / CDC

Last updated: 2027-01-01

## Gates

| Gate | Scope | Status | Evidence |
|---|---|---|---|
| G0 | `docs/SPEC.md` frozen (pointer table, full/empty, reset, data safety, predictions) | PASS | `docs/SPEC.md` |
| G1 | RTL (`reset_sync`, `ptr_sync`, `fifo_mem`, `wr_ctrl`, `rd_ctrl`, `async_fifo`), C01–C04 | PASS | `results/tb_async_fifo.log` |
| G2 | Clock ratios C05–C09, SVA C10, 20 seeds, functional coverage | PASS | `results/tb_async_fifo.log`, `results/func_cov.log` (`4/4`), `20/20` seeds |
| G3 | CDC skew experiment C11 (`GRAY=1/0`, `0..20 ns`, `N=30`) | PASS | `results/cdc_exp.log` |
| G4 | Latency & burst depth C12–C13 | PASS | `results/tb_latency_depth.log` |
| G5 | Yosys synth, `cdc_check` C14 (`0 BAD`), its self-test C16 (`7/7`), `CDC_REVIEW.md`, README | PASS | `results/yosys_synth.log`, `results/cdc_check.log`, `results/cdc_selftest.log` |
| G6 (`v1.1`) | `sky130_fd_sc_hd` synth (`181` FFs, `7,196 µm²`), `constraints/async_fifo.sdc` (Steps A/B/C), 3-corner dual-clock OpenSTA (`WR=10`, `RD=20`) | `tt`/`ff` PASS; `ss` removal **`−0.002 ns` NOT MET** | `results/asic/stat_r0.txt`, `results/asic/sta_{ss,tt,ff}_*.log` |
| CI | GitHub Actions `ci` on `main` (`2b01d5c`, `make regress`: regression + lint only) | PASS | [Actions](https://github.com/Duwoang/digital-p4-async-fifo-cdc/actions/workflows/ci.yml) |

## Notes

- **Lint:** `6/6` RTL modules PASS (`0` warnings).
- **Dual-clock STA (`ss`):** `wr_clk` setup `+2.178`, `rd_clk` setup `+7.245`, CDC `wr→rd` `+5.753`, `rd→wr` `+17.852`, removal `−0.002 ns` (**NOT MET** pre-layout). `check_setup`: 2 constant-`1` `reset_sync` `D` pins (`_1456_/D`, `_1483_/D`). `rd_clk` sweep at `ss`: `13 ns` PASS (`+0.245`), `12 ns` FAIL (`−0.755`). Evidence: `results/asic/steps_abc_ss.log`, `results/asic/rd_sweep_ss.log`, `results/asic/w2r_pointer_only_ss.log`.
- **Not run:** Yosys / `cdc_check` / `cdc_exp` / STA on CI, board demo, place and route / CTS.
