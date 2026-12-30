# Specification: Asynchronous FIFO

Status: **FROZEN v1.0**. Any later change here goes in the same commit as the RTL and the test that it affects.

## 1. Scope

| In scope | Out of scope |
|---|---|
| One dual-clock FIFO, 16 × 8, Gray-coded pointers, two-flip-flop synchronizers, one global reset released per domain; a simulation model of pointer skew; a structural CDC check | Independent reset of one side, almost-full / level outputs, AXI, UVM, formal proof, place and route, MTBF of a real cell, board demo |

## 2. Requirements

| ID | Requirement |
|---|---|
| REQ-01 | A write is accepted at `posedge wr_clk` when `wr_en && !wr_full`; no overflow |
| REQ-02 | A read is accepted at `posedge rd_clk` when `rd_en && !rd_empty`; no underflow |
| REQ-03 | Bytes come out once each, in order, for any ratio and phase of the clocks |
| REQ-04 | 16 writes without a read fill the FIFO; the 17th is refused |
| REQ-05 | Reading everything makes `rd_empty` 1; a further read is refused |
| REQ-06 | A pointer that crosses comes straight from flip-flops and changes one bit per accepted transfer |
| REQ-07 | Pointers cross through two flip-flops per bit in the receiving domain; nothing else crosses except the memory data |
| REQ-08 | `wr_full` and `rd_empty` are set without delay by their own side and released after a bounded delay (section 8) |
| REQ-09 | Reset asserts asynchronously, is released synchronously in each domain, and empties the FIFO |
| REQ-10 | `rd_data` / `rd_valid` come one `rd_clk` cycle after an accepted read |
| REQ-11 | The design tolerates a skew between pointer bits up to the limit of section 7 |
| REQ-12 | Every crossing in the netlist is listed and justified in `docs/CDC_REVIEW.md` |

## 3. Ports

See `rtl/async_fifo.sv`. `wr_en`, `wr_data`, `wr_full` belong to `wr_clk`; `rd_en`, `rd_data`, `rd_valid`, `rd_empty` belong to `rd_clk`. There is no show-ahead: this differs from the FIFO of `digital-p2-uart-fifo-ip`.

## 4. Pointers and flags

Pointers have 5 bits for 16 entries. One extra MSB (wrap bit) distinguishes **empty** (`wptr == rptr`) from **full** (same 4-bit slot index, one lap apart: MSB inverted).

Pointer values during a fill:

| Accepted writes (no read) | binary | Gray | `wr_full` |
|---|---|---|:-:|
| 0 | 00000 | 00000 | 0 |
| 1 | 00001 | 00001 | 0 |
| 7 | 00111 | 00100 | 0 |
| 8 | 01000 | 01100 | 0 |
| 15 | 01111 | 01000 | 0 |
| 16 | 10000 | 11000 | 1 |

From `7 → 8`, binary changes **4 bits** (`00111 → 01000`), while Gray changes **1 bit** (`00100 → 01100`).

| Condition | Gray pointers | Binary pointers |
|---|---|---|
| Empty | next read pointer equals the synchronized write pointer | same |
| Full | `ptr_next == {~rptr_sync[AW:AW-1], rptr_sync[AW-2:0]}` (top 2 bits inverted, rest equal) | `ptr_next == {~rptr_sync[AW], rptr_sync[AW-1:0]}` (MSB inverted, rest equal) |

Question: the flags are registered from the *next* pointer of their own side. What goes wrong when the current pointer is used? Answer: the flag asserts **one clock cycle late**, allowing a 17th write to overwrite unread data (overflow) or a 17th read to pop an empty slot (underflow).

## 5. Reset

One `arst_n` for the whole FIFO; both clocks must run. The user keeps `wr_en = rd_en = 0` until `arst_n` has been HIGH for at least 4 rising edges of **both** clocks. A request before that may be lost and is not an error of the FIFO.

Question: why is an asynchronous release dangerous, even though an asynchronous assert is not? Answer: an asynchronous release near a clock edge violates **recovery/removal timing** — different flip-flops can leave reset on different clock cycles (or go metastable), leaving pointers/FSM out of sync. `reset_sync` guarantees synchronous release inside each clock domain.

## 6. Memory data

The data bits cross from `wr_clk` flip-flops to `rd_clk` flip-flops without a synchronizer. Why is this safe, and which signal guarantees it? Answer: the memory word written at `wr_addr` stays **completely static** while unread. The synchronized `wptr_sync` prevents the reader from sampling the slot before it is written and settled, and `rptr_sync` prevents the writer from overwriting that slot until the reader has already finished reading it.

## 7. The CDC experiment

An RTL simulation moves all bits of a pointer at the same instant. On silicon each bit has its own delay, so a sample can mix old and new bits. `tb/cdc/ptr_sync.sv` gives every bit change a random delay of 0 .. `SKEW_PS`.

Prediction, written **before** running `make cdc_exp` (`wr_clk` = 10 ns, `rd_clk` = 6 .. 25 ns):

| Pointer | Skew | Pointer check | Data check |
|---|---|---|---|
| Gray | 0 | PASS | PASS |
| Gray | less than one `wr_clk` period | PASS | PASS |
| Gray | more than one `wr_clk` period | FAIL | PASS (or FAIL under stress) |
| Binary | 0 | PASS | PASS |
| Binary | 1 ns | FAIL | PASS (mostly) |
| Binary | more than one `rd_clk` period | FAIL | FAIL |

Largest skew promised as tolerable (REQ-11): **strictly less than 1 `wr_clk` period** (`< 10 ns` for `wr_clk = 10 ns`, recommended constrained budget `≤ 0.5 * T_wr`). The timing constraint that would enforce it on a real chip: `set_max_delay -datapath_only` and/or `set_bus_skew` from source pointer FFs to first synchronizer FFs (strictly `< T_wr`).

## 8. Latency and depth

Predictions, to be compared with `tb_latency_depth`.

- Time from the write edge into an empty FIFO until `rd_empty` falls: between **2** and **3** `rd_clk` periods (depending on phase: `ff1` captures in `0..1` `rd_clk`, `ff2` + `rd_empty` FF add `2` `rd_clk`).
- Longest burst of B words at full `wr_clk` speed without a stall, while the reader reads all the time, for `rd_clk` = `wr_clk` / 2 (`DEPTH = 16`). All times in `wr_clk` cycles:
  - first read accepted 3–4 `rd_clk` periods after the first write (release of `rd_empty`, then the next edge) = 6–8;
  - freed slot visible to the writer 2–3 `wr_clk` periods later (two synchronizer flip-flops and the `wr_full` flip-flop);
  - total delay L ≈ 8–11. During the burst the writer sees `(B − L) / 2` reads, so `B − (B − L) / 2 = 16` ⇒ `B = 32 − L` ⇒ **21–24 words**, depending on the phase.
- Depth needed for a burst of 64 words at the same ratio: `64 − (64 − L) / 2 = 32 + L / 2` ≈ 36–38 words, next power of two: **64**.

## 9. Test matrix

Results are recorded in [STATUS.md](../STATUS.md).

| Test | REQ | Stimulus | Expected | Where |
|---|---|---|---|---|
| C01 | 09 | reset, both clocks running | `rd_empty` 1, `wr_full` 0, `rd_valid` 0 | `tb_async_fifo` |
| C02 | 01, 02, 10 | one byte | same byte, one cycle after the read | `tb_async_fifo` |
| C03 | 04 | fill, keep writing | 16 accepted, then refused | `tb_async_fifo` |
| C04 | 05 | drain, keep reading | 16 bytes, then refused | `tb_async_fifo` |
| C05 | 03 | random traffic, equal clock periods, shifted phase | order kept | `tb_async_fifo` |
| C06 | 03 | `rd_clk` 2x faster | order kept | `tb_async_fifo` |
| C07 | 03 | `rd_clk` 2x slower | order kept | `tb_async_fifo` |
| C08 | 03 | periods that are not multiples | order kept | `tb_async_fifo` |
| C09 | 09 | reset in the middle of traffic | old data gone, new data correct | `tb_async_fifo` |
| C10 | 06 | every test | assertion: one bit changes | `sva/async_fifo_sva.sv` |
| C11 | 11 | `make cdc_exp` | table of section 7 | `tb_cdc_skew` |
| C12 | 08 | one write into an empty FIFO, ≥ 40 phases | latency inside the predicted range | `tb_latency_depth` |
| C13 | 08 | bursts of growing length | longest burst close to the prediction | `tb_latency_depth` |
| C14 | 06, 07, 12 | `make cdc_check` | 0 BAD | `scripts/cdc_check.sh` |
| C16 | 12 | `scripts/cdc_selftest.sh`: CDC faults injected one at a time | every fault reported as BAD | `scripts/cdc_selftest.sh` |
| C15 | — | lint, Yosys, clean checkout | no warning, no latch, CI green | `scripts/`, `.github/workflows/ci.yml` |

Not included: other widths and depths, long random regressions, a bridge to the UART. They would repeat what `digital-p2-uart-fifo-ip` covers.
