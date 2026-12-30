# Future work

- Pointer check for the read pointer in the write domain, so that the `wr_full` path is covered like `rd_empty`.
- `ASYNC_REG` attribute on the synchronizer flip-flops, so that an FPGA tool places the two stages next to each other.
