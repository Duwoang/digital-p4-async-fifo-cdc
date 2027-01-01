# Asynchronous FIFO & CDC Experiment in SystemVerilog

[![ci](https://github.com/Duwoang/digital-p4-async-fifo-cdc/actions/workflows/ci.yml/badge.svg)](https://github.com/Duwoang/digital-p4-async-fifo-cdc/actions/workflows/ci.yml)

A dual-clock `16×8` asynchronous FIFO using Gray-coded pointers and two-flip-flop synchronizers, with an experiment that shows a clock-crossing bug ordinary RTL simulation cannot see, a structural check of every crossing in the netlist, and two-clock timing analysis.

Author: **DungHoang**, Electronics & Telecommunications student at HCMUT. Companion projects: [verilog-datapath-arithmetic](https://github.com/Duwoang/verilog-datapath-arithmetic) (architecture comparison), [digital-p1-rtl-cpu9](https://github.com/Duwoang/digital-p1-rtl-cpu9) (9-bit CPU, FSM and datapath control), [digital-p2-uart-fifo-ip](https://github.com/Duwoang/digital-p2-uart-fifo-ip) (UART IP, verification), [digital-p3-apb3-timer-pwm](https://github.com/Duwoang/digital-p3-apb3-timer-pwm) (bus peripheral, timing constraints and STA).

## At a Glance

| | |
| :--- | :--- |
| **Design** | `async_fifo` (16×8, non-show-ahead, registered `rd_data`/`rd_valid`), `reset_sync` × 2 (async assert, sync release), `ptr_sync` × 2 (2-FF per bit), `wr_ctrl` / `rd_ctrl` (`GRAY = 1` default; `0` for experiment), `fifo_mem` |
| **Verification** | `3/3` TBs PASS (`tb_async_fifo`, `tb_cdc_skew`, `tb_latency_depth`), `6/6` lint PASS (`0` warnings), `4/4` SVA cover points hit, `20/20` random seeds PASS across 4 clock ratios |
| **CDC** | 3 crossing groups, 0 BAD in the structural check; the checker itself is tested with injected faults (7 / 7) |
| **ASIC** (pre-layout) | `sky130_fd_sc_hd`: 181 flip-flops, 7,196 µm²; two-clock STA at 3 corners. All setup checks met; removal at `ss` misses by 0.002 ns |

Specification: [docs/SPEC.md](docs/SPEC.md) · CDC review: [docs/CDC_REVIEW.md](docs/CDC_REVIEW.md) · status: [STATUS.md](STATUS.md) · bug log: [notes/bugs.md](notes/bugs.md) · tool versions: [docs/TOOLCHAIN.md](docs/TOOLCHAIN.md) · future work: [notes/improvements.md](notes/improvements.md)

![Block diagram](docs/block_diagram.png)

## Key Result: CDC Skew Experiment (`wr_clk = 10 ns`, `rd_clk = 6..25 ns`, `30` seeds/row)

From [results/cdc_exp.log](results/cdc_exp.log) (`tb_cdc_skew`, ~`10,000` words per row):

| Pointer | Max skew (`SKEW_PS`) | Pointer check | Data check |
| :--- | :---: | :---: | :---: |
| Gray | `0` – `9,000 ps` | **`30/30 ok`** | **`30/30 ok`** |
| Gray | `12,000 ps` | `27/30 ok` | `30/30 ok` |
| Gray | `15,000 ps` | `14/30 ok` | `30/30 ok` |
| Gray | `20,000 ps` | `5/30 ok` | `30/30 ok` |
| **Binary (`GRAY=0`)** | **`0` (normal RTL sim)** | **`30/30 ok`** | **`30/30 ok`** |
| **Binary (`GRAY=0`)** | **`1,000 ps`** | **`3/30 ok`** | **`30/30 ok`** |
| Binary (`GRAY=0`) | `3,000` – `9,000 ps` | `0/30 ok` | `30/30 ok` |
| Binary (`GRAY=0`) | `12,000 ps` | `0/30 ok` | `22/30 ok` |
| Binary (`GRAY=0`) | `15,000 ps` | `0/30 ok` | `6/30 ok` |
| Binary (`GRAY=0`) | `20,000 ps` | `0/30 ok` | `1/30 ok` |

![CDC pointer-skew experiment](docs/cdc_skew_exp.svg)

1. **Without skew, simulation cannot tell the two apart.** Both pointer types score 30 / 30.
2. **With 1 ns of skew the binary pointer is already wrong (3 / 30), but the data check still passes.** The pointer itself must be checked.
3. **Gray code has a limit too.** It holds while the skew is below one `wr_clk` period (10 ns) and starts to fail at 12 ns.

## Latency & Burst Depth (`wr_clk = 100 MHz`, `rd_clk = 50 MHz`, `DEPTH = 16`)

From [results/tb_latency_depth.log](results/tb_latency_depth.log):
- Empty write → `rd_empty` falls: predicted **`2–3` `rd_clk`**, measured **`2.00–2.96` `rd_clk`** (40 phases).
- Longest back-to-back burst without `wr_full` (continuous read): predicted **`21–24` words** ([derivation](docs/SPEC.md#8-latency-and-depth), corrected once after the first measurement: [bug log](notes/bugs.md)), measured **`22–23` words** (8 phases).

## Structural CDC Check (`make cdc_check`)

From [results/cdc_check.log](results/cdc_check.log): `181` flip-flops, `3` crossing groups, **`0` BAD** (`SYNC` `wptr` 5b, `SYNC` `rptr` 5b, `MEM` `u_mem.mem` 8b, plus `RESET` `arst_n`/`wr_rst_n`/`rd_rst_n`).

`0` BAD means something only if the checker can also say BAD. [scripts/cdc_selftest.sh](scripts/cdc_selftest.sh) injects 6 CDC faults (logic in a crossing, one-flip-flop synchronizers, raw or wrong-domain resets) and all 6 are reported; a 7th case confirms the known blind spot, binary pointers ([log](results/cdc_selftest.log)).

## Two-Clock STA (`sky130_fd_sc_hd`, pre-layout)

How should the crossing be constrained? The same netlist at `ss`, with `wr_clk` = 10 ns and `rd_clk` = 12 ns ([log](results/asic/steps_abc_ss.log)):

| Constraint between the clocks | `wr → rd` | `rd → wr` | Meaning |
| :--- | :---: | :---: | :--- |
| none | −2.447 ns | −0.348 ns | False violations: the tool assumes a fixed phase between the clocks |
| `set_clock_groups -asynchronous` | no path | no path | Clean report, but nothing limits the skew between pointer bits |
| `set_max_delay` of one source period (used here) | +5.753 ns | +9.852 ns | Every crossing bit stays below the limit found in the experiment above |

The second and third must not be combined: `set_clock_groups` removes the paths that `set_max_delay` should check.

Result with `wr_clk` = 10 ns and `rd_clk` = 20 ns:

| Worst slack | `ss` (−40 °C, 1.40 V) | `tt` (25 °C, 1.80 V) | `ff` (−40 °C, 1.95 V) |
| :--- | :---: | :---: | :---: |
| `wr_clk` setup | +2.178 ns | +5.608 ns | +6.112 ns |
| `rd_clk` setup | +7.245 ns | +12.636 ns | +13.132 ns |
| `wr → rd` (limit 10 ns) | +5.753 ns | +8.824 ns | +9.362 ns |
| `rd → wr` (limit 20 ns) | +17.852 ns | +19.513 ns | +19.698 ns |
| `wr_clk` hold / removal | **−0.002 ns** | +0.166 ns | +0.095 ns |
| `rd_clk` hold / removal | +0.015 ns | +0.180 ns | +0.105 ns |

- **The target is not met at `ss`:** reset removal misses by 0.002 ns. The clock uncertainty was not lowered to hide it; a real flow would fix it with the clock tree and a buffer.
- **The worst crossing path is the FIFO data, not a pointer.** The pointers go straight from flip-flop to flip-flop (slack +7.850 ns); the data passes the read multiplexer.
- At `ss`, `rd_clk` can go down to 13 ns; 12 ns fails.

Paths, remaining `check_setup` messages and logs: [docs/CDC_REVIEW.md](docs/CDC_REVIEW.md). Constraints: [constraints/async_fifo.sdc](constraints/async_fifo.sdc).

## Verification Approach

- **Function:** `tb_async_fifo` compares every byte with a queue model for 4 clock ratios (equal, 2× faster, 2× slower, not a multiple), plus reset during traffic; 20 random seeds.
- **Assertions (SVA):** one-bit pointer change, no overflow, no underflow, `rd_valid` timing. Each property uses the clock of one domain only.
- **Two independent checks in the skew experiment:** data order (black box) and pointer plausibility (white box), because the first one misses most binary-pointer errors.
- **Predict, then measure:** latency, burst length and skew limits are derived in the specification and compared with the logs.

## Specifications & Assumptions

- **Pointers:** 5 bits for 16 entries; the extra bit separates full from empty.
- **Flags:** set without delay by their own side, released 2–3 cycles late (safe direction).
- **Reset:** one global `arst_n`, asynchronous assert, synchronous release per domain; both clocks must run, and `wr_en = rd_en = 0` for at least 4 edges of both clocks after release.
- **Read port:** `rd_data` / `rd_valid` come one `rd_clk` cycle after an accepted read (no show-ahead, unlike the FIFO of the UART project).
- **Skew budget:** less than one source clock period between pointer bits.

## Limitations

- `cdc_check.py` verifies structure only (it cannot tell Gray from binary — that requires SVA + `cdc_exp` + manual review).
- `tb/cdc/ptr_sync.sv` models bit-to-bit skew only, not physical metastability or MTBF.
- Single global `arst_n` (requires both clocks running); no almost-full or level ports.
- Timing is pre-layout only: ideal clocks, no wire parasitics, no place-and-route, no board run.

## What I Learned

1. **A passing simulation says little about CDC.** Binary pointers score `30/30` with no skew; even with skew, the data check stays clean long after the pointer is wrong.
2. **Two clocks with a simple ratio only meet in a few positions.** The first latency test used 40 delays but measured the same two phases every time; shifting the phase of `rd_clk` itself gave the real range.
3. **A prediction must count every flip-flop.** The first burst estimate left out the flag registers and was 1–2 words too high.
4. **A clean timing report can mean that nothing was checked.** `set_clock_groups` made every crossing disappear from the report.
5. **A checker needs its own test.** Removing the reset synchronizers passed every testbench and the first version of `cdc_check.py`; the self-test now covers this fault.

## Sources & AI Assistance

- Clifford E. Cummings, *Simulation and Synthesis Techniques for Asynchronous FIFO Design* (SNUG 2002).
- AI tools (Claude) set the direction of the project and prepared the skeleton: the RTL structure, the scripts, the skew model `tb/cdc/ptr_sync.sv` and the diagrams. The author implemented the RTL, the assertions and the testbenches on that skeleton, then the constraints and the STA runs of v1.1 following a written guide. AI also helped with the review (the reset fault in the checker, a few extra tests) and the wording of the documents.

## Quick Start

```bash
make regress                        # 3 TBs + 6 lint checks
make seeds T=tb_async_fifo N=20     # 20 seeds across 4 clock ratios
make cov                            # SVA cover points (4/4)
make synth                          # Yosys sanity check
make cdc_check                      # structural netlist CDC audit
bash scripts/cdc_selftest.sh        # CDC faults the checker must report
make cdc_exp N=30                   # Gray vs binary skew sweep
make libs                           # fetch & SHA-256 check 3 sky130 corners
make synth_sky130                   # Yosys -> sky130_fd_sc_hd netlist
make sta WR=10 RD=20                # 3-corner dual-clock OpenSTA
```

```text
rtl/          synthesizable RTL (6 modules)
tb/           testbenches; tb/cdc/ holds the simulation model of pointer skew
sva/          assertions and cover points, attached with bind
constraints/  dual-clock CDC SDC used by OpenSTA
common/       shared check macros
docs/         specification, CDC review, toolchain notes, figures and their sources
results/      logs; results/asic/ holds sky130 netlist and 3-corner CDC STA logs
notes/        bug log and future work
scripts/      regression, lint, coverage, seeds, synthesis, CDC check/self-test/STA, skew exp, plot
```
