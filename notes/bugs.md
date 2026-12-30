# Bug log

| Date | Module | Symptom | Root cause | Fix | Regression guard |
|---|---|---|---|---|---|
| 2026-12-22 | `tb/tb_async_fifo.sv` | `C04_drained_16` reported `exp=10 got=11` (`17` instead of `16`) on all 4 clock ratios | `while (!rd_empty)` checked `rd_empty` before `@(negedge rd_clk)` and incremented `rd_cnt` unconditionally on the extra edge | Counted accepted reads using `#1; if (rd_valid) rd_cnt++` after `posedge rd_clk` | `tb_async_fifo` (`PASS`, `20/20` seeds) |
| 2026-12-22 | `tb/tb_latency_depth.sv` | Latency always between 2.25 and 2.75 periods, although 40 different delays were used | Waiting for `@(negedge wr_clk)` after the delay moved every sample back to the same two clock phases (ratio 1:2, same start) | The phase of `rd_clk` itself is shifted for every sample; measured range is now 2.00–2.96 | `tb_latency_depth` |
| 2026-12-22 | `docs/SPEC.md` section 8 | Predicted burst 23–25 words, measured 22–23 | The estimate left out the flag flip-flops on both sides | New derivation: 21–24 words | `C13` checks 21–24 |
| 2026-12-22 | `tb/tb_async_fifo.sv` | Mutant with a synchronous reset escaped | Every reset test waited for clock edges before looking | Added `C09b`: flags must change 0.1 ns after `arst_n` falls, without a clock edge | `tb_async_fifo` |
| 2026-12-30 | `scripts/cdc_check.py` | Reset synchronizers bypassed (`rst_n = arst_n`): all testbenches passed and the check still said `0 BAD` | Any reset pin driven by the input port was accepted | The raw reset may drive only the two synchronizer flip-flops; all other reset pins must come from the second one | `scripts/cdc_selftest.sh` (`7/7`) |
