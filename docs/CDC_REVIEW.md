# CDC Review

Every path between `wr_clk` and `rd_clk`. The list comes from `make cdc_check` ([results/cdc_check.log](../results/cdc_check.log)); the last two columns are the review.

| Crossing | Bits | Structure | Why it is safe | What could still break it |
|---|:-:|---|---|---|
| Write pointer → `rd_clk` (`wptr → u_sync_w2r.ff1`) | 5 | `SYNC` — registered `wptr` FF → 2-FF `ptr_sync` (no logic between stages) | Gray-coded (`$onehot0` asserted in `async_fifo_sva`); at most 1 bit changes per `wr_clk` cycle, so sampling during transition yields either the old or new valid pointer | Wire skew between pointer bits `≥ 1 wr_clk` period (seen in `cdc_exp`: `9 ns` passes, `12 ns` fails with a `10 ns` `wr_clk`), or omitting the source `wptr` FF |
| Read pointer → `wr_clk` (`rptr → u_sync_r2w.ff1`) | 5 | `SYNC` — registered `rptr` FF → 2-FF `ptr_sync` (no logic between stages) | Same Gray-code + 2-FF protection; worst case `wr_full` stays `1` slightly longer (conservative, never overflows) | Wire skew `≥ 1 rd_clk` period, or combinational logic inserted before `ff1` / between `ff1` and `ff2` |
| Memory → `rd_data` (`u_mem.mem → rd_data`) | 8 | `MEM` — async array read into `rd_clk` output FF on `rd_ok` | Address `rd_addr` is only accepted when `!rd_empty` (i.e., after `wptr_sync` has crossed), and `wr_addr` cannot overwrite that slot until `rptr_sync` crosses back; data is static during sampling | Any bug in full/empty flag logic (1-cycle late flag, wrong Gray comparison, or pointer width mismatch) |
| `arst_n` → each domain (`wr_rst_n`, `rd_rst_n`) | 1 | `RESET` — `reset_sync` (async assert, 2-FF sync release) per domain (`20` + `21` async-reset pins) | Each domain leaves reset on its own clock edge, so recovery/removal is met behind the synchronizer; `wr_en = rd_en = 0` for `≥ 4` edges covers the different release times | Stopping one clock during reset, or releasing reset while traffic is already active |

## Timing constraints (executed in OpenSTA `2.3.1`, `sky130_fd_sc_hd`)

Constraints live in [constraints/async_fifo.sdc](../constraints/async_fifo.sdc) and are checked across `ss`, `tt`, `ff` by [scripts/sta_cdc.tcl](../scripts/sta_cdc.tcl) (logs in `results/asic/sta_*.log`).

| Path | Executed SDC constraint | Value & measured result (`WR = 10 ns`, `RD = 20 ns`, `ss`) |
|---|---|---|
| `wr_clk → rd_clk` (pointer + mem read mux) | `set_max_delay -ignore_clock_latency -from [get_clocks wr_clk] -to [get_clocks rd_clk] $wr_period` | Max `10 ns` (`< T_src`, matches `cdc_exp` failure onset at `12 ns`); worst overall is memory read mux (`3.900 ns`, slack **`+5.753 ns`**), while pointer-only (`u_sync_w2r` `ff1`) is `1.286 ns` (slack **`+7.850 ns`**) |
| `rd_clk → wr_clk` (pointer `rptr → ff1`) | `set_max_delay -ignore_clock_latency -from [get_clocks rd_clk] -to [get_clocks wr_clk] $rd_period` | Max `20 ns` (`< T_src`); direct FF-to-FF (`1.285 ns`, slack **`+17.852 ns`**) |
| Cross-domain hold | `set_false_path -hold` (both directions) | Phase between async clocks is arbitrary, so hold across domains is meaningless |
| `arst_n` | `set_input_delay 0.00` + `set_false_path -from [get_ports arst_n]` | Async reset synchronized per domain (`input_delay` kept so `check_setup` stays clean) |
| Between `ff1 → ff2` (P&R intent) | `ASYNC_REG` / tight placement (not modeled pre-layout) | Maximize remaining cycle time for metastability resolution (MTBF) |

Why **not** `set_clock_groups -asynchronous`? Tested in Step B (`WR = 10`, `RD = 12`, `ss`): it reports `No paths found` on both directions and silently overrides `set_max_delay` if both are present — leaving P&R free to route one Gray pointer bit longer than `T_src`. With Step C only, `wr→rd` passes `+5.753 ns` and `rd→wr` passes `+9.852 ns` (vs false violations `−2.447` / `−0.348 ns` in Step A).

Details of the STA run (`ss`; cell names from `results/asic/net_r0.v`):

- Worst `wr_clk → rd_clk` path: `_1621_/Q`, 7 cells of the read multiplexer, `_1458_/D`; 3.900 ns.
- Pointer bits only: `_1552_ … _1556_` to `_1489_ … _1493_`, 1.286 ns ([log](../results/asic/w2r_pointer_only_ss.log)). Opposite direction: `_1590_ → _1511_`, 1.285 ns.
- `check_setup` lists 2 unconstrained endpoints, `_1456_/D` and `_1483_/D`: the constant-1 inputs of the first flip-flop of each `reset_sync`.
- `rd_clk` sweep: 13 ns passes (+0.245 ns), 12 ns fails (−0.755 ns) ([log](../results/asic/rd_sweep_ss.log)).
- Input delay is 30% and output delay 20% of the period; a tighter external budget leaves less margin.

Note on pre-layout `ss` removal: `reset_sync` → `_1502_/RESET_B` reports **`−0.002 ns` (VIOLATED)** at `ss` (ideal clock, `0.100 ns` uncertainty). Do not lower uncertainty to hide it; CTS/post-layout buffering is out of scope.

## What this review does not prove

- `scripts/cdc_check.py` checks **structure only**; `scripts/cdc_selftest.sh` shows which faults it finds. It accepts binary pointers (`GRAY = 0`); confirming that a multi-bit crossing is truly Gray-coded relies on `async_fifo_sva` (`a_wptr_one_bit`, `a_rptr_one_bit`), the skew experiment (`make cdc_exp`), and this manual review.
- `tb/cdc/ptr_sync.sv` models random bit-to-bit skew (mixed old/new bits), **not** physical metastability voltage/time behavior; no MTBF figure is claimed.
