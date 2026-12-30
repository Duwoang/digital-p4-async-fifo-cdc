// async_fifo: dual-clock FIFO, 16 x 8 by default. Structure only: no logic at this level.
module async_fifo #(
  parameter int WIDTH = 8,
  parameter int DEPTH = 16,         // power of two, >= 4
  parameter int GRAY  = 1           // 0 only for the CDC experiment (SPEC section 7)
)(
  input  logic             arst_n,  // global asynchronous reset, both clocks running
  // write side (wr_clk)
  input  logic             wr_clk, wr_en,
  input  logic [WIDTH-1:0] wr_data,
  output logic             wr_full,
  // read side (rd_clk)
  input  logic             rd_clk, rd_en,
  output logic [WIDTH-1:0] rd_data,
  output logic             rd_valid, rd_empty
);
  localparam int AW = $clog2(DEPTH);
  // Keep these names: sva/async_fifo_sva.sv and tb/tb_cdc_skew.sv use them.
  logic          wr_rst_n, rd_rst_n, wr_ok, rd_ok;
  logic [AW-1:0] wr_addr, rd_addr;
  logic [AW:0]   wptr, rptr;             // each in its own clock domain
  logic [AW:0]   wptr_sync, rptr_sync;   // after ptr_sync, in the other domain

  reset_sync u_rst_wr (.clk(wr_clk), .arst_n(arst_n), .rst_n(wr_rst_n));
  reset_sync u_rst_rd (.clk(rd_clk), .arst_n(arst_n), .rst_n(rd_rst_n));

  ptr_sync #(.W(AW + 1)) u_sync_w2r (.clk(rd_clk), .rst_n(rd_rst_n), .d(wptr), .q(wptr_sync));
  ptr_sync #(.W(AW + 1)) u_sync_r2w (.clk(wr_clk), .rst_n(wr_rst_n), .d(rptr), .q(rptr_sync));

  wr_ctrl #(.AW(AW), .GRAY(GRAY)) u_wr (
    .clk       (wr_clk),
    .rst_n     (wr_rst_n),
    .wr_en     (wr_en),
    .rptr_sync (rptr_sync),
    .wr_full   (wr_full),
    .wr_ok     (wr_ok),
    .addr      (wr_addr),
    .wptr      (wptr)
  );

  rd_ctrl #(.AW(AW), .GRAY(GRAY)) u_rd (
    .clk       (rd_clk),
    .rst_n     (rd_rst_n),
    .rd_en     (rd_en),
    .wptr_sync (wptr_sync),
    .rd_empty  (rd_empty),
    .rd_ok     (rd_ok),
    .rd_valid  (rd_valid),
    .addr      (rd_addr),
    .rptr      (rptr)
  );

  fifo_mem #(.WIDTH(WIDTH), .DEPTH(DEPTH)) u_mem (
    .wr_clk  (wr_clk),
    .wr_ok   (wr_ok),
    .wr_addr (wr_addr),
    .wr_data (wr_data),
    .rd_clk  (rd_clk),
    .rd_ok   (rd_ok),
    .rd_addr (rd_addr),
    .rd_data (rd_data)
  );
endmodule
