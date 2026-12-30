# CDC Review

Every path between `wr_clk` and `rd_clk`. The list comes from `make cdc_check` ([results/cdc_check.log](../results/cdc_check.log)); the last two columns are the review.

| Crossing | Bits | Structure | Why it is safe | What could still break it |
|---|:-:|---|---|---|
| Write pointer → `rd_clk` (`wptr → u_sync_w2r.ff1`) | 5 | `SYNC` — registered `wptr` FF → 2-FF `ptr_sync` (no logic between stages) | Gray-coded (`$onehot0` asserted in `async_fifo_sva`); at most 1 bit changes per `wr_clk` cycle, so sampling during transition yields either the old or new valid pointer | Wire skew between pointer bits `≥ 1 wr_clk` period (seen in `cdc_exp`: `9 ns` passes, `12 ns` fails with a `10 ns` `wr_clk`), or omitting the source `wptr` FF |
| Read pointer → `wr_clk` (`rptr → u_sync_r2w.ff1`) | 5 | `SYNC` — registered `rptr` FF → 2-FF `ptr_sync` (no logic between stages) | Same Gray-code + 2-FF protection; worst case `wr_full` stays `1` slightly longer (conservative, never overflows) | Wire skew `≥ 1 rd_clk` period, or combinational logic inserted before `ff1` / between `ff1` and `ff2` |
| Memory → `rd_data` (`u_mem.mem → rd_data`) | 8 | `MEM` — async array read into `rd_clk` output FF on `rd_ok` | Address `rd_addr` is only accepted when `!rd_empty` (i.e., after `wptr_sync` has crossed), and `wr_addr` cannot overwrite that slot until `rptr_sync` crosses back; data is static during sampling | Any bug in full/empty flag logic (1-cycle late flag, wrong Gray comparison, or pointer width mismatch) |
| `arst_n` → each domain (`wr_rst_n`, `rd_rst_n`) | 1 | `RESET` — `reset_sync` (async assert, 2-FF sync release) per domain (`20` + `21` async-reset pins) | Each domain leaves reset on its own clock edge, so recovery/removal is met behind the synchronizer; `wr_en = rd_en = 0` for `≥ 4` edges covers the different release times | Stopping one clock during reset, or releasing reset while traffic is already active |

## Timing constraints a real implementation would need

Intent only (Vivado syntax); not run in this repository.

| Path | Constraint | Value and reason |
|---|---|---|
| Pointer FF → first sync FF (`wptr/rptr → ff1`) | `set_max_delay -datapath_only` + `set_bus_skew` | **`< T_src`** (e.g., `≤ 5 ns` for `wr_clk = 10 ns`, leaving 2× margin below the measured `12 ns` failure onset in `cdc_exp`) |
| Between the two sync FFs (`ff1 → ff2`) | `ASYNC_REG` / tight placement, minimal delay | Maximize remaining cycle time for metastability resolution (improves MTBF) |
| Memory → `rd_data` | `set_max_delay -datapath_only` (or false path if statically stable across full round-trip) | `< 2 * T_rd` (data is held static across the full `wptr` sync delay before `rd_ok` fires) |

Why not simply `set_clock_groups -asynchronous` on the two clocks? Because `-asynchronous` cuts **all** timing checks between the clocks — the P&R tool is then free to route one bit of a Gray pointer 15 ns longer than another bit, silently breaking the `< 1 * T_src` skew requirement needed for Gray code safety.

## What this review does not prove

- `scripts/cdc_check.py` checks **structure only**; `scripts/cdc_selftest.sh` shows which faults it finds. It accepts binary pointers (`GRAY = 0`); confirming that a multi-bit crossing is truly Gray-coded relies on `async_fifo_sva` (`a_wptr_one_bit`, `a_rptr_one_bit`), the skew experiment (`make cdc_exp`), and this manual review.
- `tb/cdc/ptr_sync.sv` models random bit-to-bit skew (mixed old/new bits), **not** physical metastability voltage/time behavior; no MTBF figure is claimed.
