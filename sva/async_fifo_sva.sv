// async_fifo_sva: assertions and cover points for async_fifo, attached with `bind` (the RTL is not edited).
// Every property uses the clock and reset of ONE domain only.
module async_fifo_sva #(
  parameter int WIDTH = 8,
  parameter int DEPTH = 16,
  parameter int GRAY  = 1,
  parameter int AW    = $clog2(DEPTH)
)(
  input logic             wr_clk, wr_rst_n, wr_en, wr_full, wr_ok,
  input logic [WIDTH-1:0] wr_data,
  input logic [AW:0]      wptr,
  input logic             rd_clk, rd_rst_n, rd_en, rd_empty, rd_ok, rd_valid,
  input logic [WIDTH-1:0] rd_data,
  input logic [AW:0]      rptr
);
  logic _unused_ok;
  assign _unused_ok = &{1'b0, wr_data, rd_data};

  // Write domain
  a_wptr_one_bit: assert property (@(posedge wr_clk) disable iff (!wr_rst_n)
      GRAY == 0 || $onehot0(wptr ^ $past(wptr)))
    else $fatal(1, "FAIL a_wptr_one_bit");

  a_no_overflow: assert property (@(posedge wr_clk) disable iff (!wr_rst_n)
      (wr_en && wr_full) |=> (wptr == $past(wptr)))
    else $fatal(1, "FAIL a_no_overflow");

  c_write_while_full: cover property (@(posedge wr_clk) disable iff (!wr_rst_n) wr_en && wr_full);
  c_full_released:    cover property (@(posedge wr_clk) disable iff (!wr_rst_n) $past(wr_rst_n) && $past(wr_full) && !wr_full);
  c_wptr_wrap:        cover property (@(posedge wr_clk) disable iff (!wr_rst_n) $past(wr_rst_n) && ($past(wptr[AW]) != wptr[AW]));

  // Read domain
  a_rptr_one_bit: assert property (@(posedge rd_clk) disable iff (!rd_rst_n)
      GRAY == 0 || $onehot0(rptr ^ $past(rptr)))
    else $fatal(1, "FAIL a_rptr_one_bit");

  a_no_underflow: assert property (@(posedge rd_clk) disable iff (!rd_rst_n)
      (rd_en && rd_empty) |=> (rptr == $past(rptr)))
    else $fatal(1, "FAIL a_no_underflow");

  a_valid_after_read: assert property (@(posedge rd_clk) disable iff (!rd_rst_n)
      $past(rd_rst_n) |-> (rd_valid == $past(rd_ok)))
    else $fatal(1, "FAIL a_valid_after_read rd_valid=%0b prev_rd_ok=%0b", rd_valid, $past(rd_ok));

  c_read_while_empty: cover property (@(posedge rd_clk) disable iff (!rd_rst_n) rd_en && rd_empty);
endmodule

bind async_fifo async_fifo_sva #(.WIDTH(WIDTH), .DEPTH(DEPTH), .GRAY(GRAY)) u_sva (.*);
