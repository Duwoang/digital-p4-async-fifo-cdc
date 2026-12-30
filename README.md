# Asynchronous FIFO & CDC Experiment in SystemVerilog

[![ci](https://github.com/Duwoang/digital-p4-async-fifo-cdc/actions/workflows/ci.yml/badge.svg)](https://github.com/Duwoang/digital-p4-async-fifo-cdc/actions/workflows/ci.yml)

A dual-clock `16×8` asynchronous FIFO using Gray-coded pointers and two-flip-flop synchronizers, paired with a **pointer-skew CDC experiment** that exposes a classic bug ordinary RTL simulation completely misses, plus a structural netlist CDC check.

Author: **DungHoang**, Electronics & Telecommunications student at HCMUT. Companion projects: [verilog-datapath-arithmetic](https://github.com/Duwoang/verilog-datapath-arithmetic) (architecture comparison), [digital-p1-rtl-cpu9](https://github.com/Duwoang/digital-p1-rtl-cpu9) (9-bit CPU, FSM and datapath control), [digital-p2-uart-fifo-ip](https://github.com/Duwoang/digital-p2-uart-fifo-ip) (UART IP, verification), [digital-p3-apb3-timer-pwm](https://github.com/Duwoang/digital-p3-apb3-timer-pwm) (bus peripheral, timing constraints and STA).

## At a Glance

| | |
| :--- | :--- |
| **Design** | `async_fifo` (16×8, non-show-ahead, registered `rd_data`/`rd_valid`), `reset_sync` × 2 (async assert, sync release), `ptr_sync` × 2 (2-FF per bit), `wr_ctrl` / `rd_ctrl` (`GRAY = 1` default; `0` for experiment), `fifo_mem` |
| **Verification** | `3/3` TBs PASS (`tb_async_fifo`, `tb_cdc_skew`, `tb_latency_depth`), `6/6` lint PASS (`0` warnings), `4/4` SVA cover points hit, `20/20` random seeds PASS across 4 clock ratios |
| **CDC & Synthesis** | `make cdc_check`: **`181` FFs, `3` crossing groups, `0` BAD** (checker self-test `7/7`); `make cdc_exp N=30`: Gray vs binary across `0..20 ns` random per-bit skew |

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

Three takeaways:
1. **Ordinary RTL simulation (`skew = 0`) cannot distinguish Gray from broken binary pointers** — both score `30/30`.
2. **At just `1 ns` skew, binary pointers are already corrupted (`3/30 ok`), yet data check still reports `30/30 ok`** — you must assert/check the pointer itself, not just end-to-end data.
3. **Gray code is NOT unconditionally safe** — it holds `30/30` while skew `< wr_clk` (`10 ns`), then starts failing at `12 ns` when consecutive transitions overlap.

## Latency & Burst Depth (`wr_clk = 100 MHz`, `rd_clk = 50 MHz`, `DEPTH = 16`)

From [results/tb_latency_depth.log](results/tb_latency_depth.log):
- Empty write → `rd_empty` falls: predicted **`2–3` `rd_clk`**, measured **`2.00–2.96` `rd_clk`** (40 phases).
- Longest back-to-back burst without `wr_full` (continuous read): predicted **`21–24` words** ([derivation](docs/SPEC.md#8-latency-and-depth), corrected once after the first measurement: [bug log](notes/bugs.md)), measured **`22–23` words** (8 phases).

## Structural CDC Check (`make cdc_check`)

From [results/cdc_check.log](results/cdc_check.log): `181` flip-flops, `3` crossing groups, **`0` BAD** (`SYNC` `wptr` 5b, `SYNC` `rptr` 5b, `MEM` `u_mem.mem` 8b, plus `RESET` `arst_n`/`wr_rst_n`/`rd_rst_n`).

`0` BAD means something only if the checker can also say BAD. [scripts/cdc_selftest.sh](scripts/cdc_selftest.sh) injects 6 CDC faults (logic in a crossing, one-flip-flop synchronizers, raw or wrong-domain resets) and all 6 are reported; a 7th case confirms the known blind spot, binary pointers ([log](results/cdc_selftest.log)).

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
- Single global `arst_n` (requires both clocks running); no almost-full/level ports, no P&R / real silicon timing constraints.

## What I Learned

1. **A passing simulation says little about CDC.** Binary pointers score `30/30` with no skew; even with skew, the data check stays clean long after the pointer is wrong.
2. **Two clocks with a simple ratio only meet in a few positions.** The first latency test used 40 delays but measured the same two phases every time; shifting the phase of `rd_clk` itself gave the real range.
3. **A prediction must count every flip-flop.** The first burst estimate left out the flag registers and was 1–2 words too high.
4. **A checker needs its own test.** Removing the reset synchronizers passed every testbench and the first version of `cdc_check.py`; the self-test now covers this fault.

## Sources & AI Assistance

- Clifford E. Cummings, *Simulation and Synthesis Techniques for Asynchronous FIFO Design* (SNUG 2002).
- AI tools (Claude) suggested the RTL structure and prepared the starting skeleton, scripts, `tb/cdc/ptr_sync.sv` and diagrams; the author wrote and implemented the RTL, assertions and testbenches from them. AI also helped with the final review: a few extra tests and the documentation. All results are backed by logs in `results/`.

## Quick Start

```bash
make regress                        # 3 TBs + 6 lint checks
make seeds T=tb_async_fifo N=20     # 20 seeds across 4 clock ratios
make cov                            # SVA cover points (4/4)
make synth                          # Yosys sanity check
make cdc_check                      # structural netlist CDC audit
bash scripts/cdc_selftest.sh        # CDC faults the checker must report
make cdc_exp N=30                   # Gray vs binary skew sweep
```

```text
rtl/      synthesizable RTL (6 modules)
tb/       testbenches; tb/cdc/ holds the simulation model of pointer skew
sva/      assertions and cover points, attached with bind
common/   shared check macros
docs/     specification, CDC review, toolchain notes, figures and their sources
results/  logs behind every number in this README
notes/    bug log and future work
scripts/  regression, lint, coverage, seeds, synthesis, CDC check and self-test, skew experiment, plot
```
