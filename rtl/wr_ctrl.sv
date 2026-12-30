// wr_ctrl: write pointer and full flag, wr_clk domain only. REQ-01, REQ-04, REQ-06, REQ-08 (SPEC section 4).
module wr_ctrl #(
  parameter int AW   = 4,          // address bits; pointers have AW + 1 bits
  parameter int GRAY = 1           // 0 = binary pointers: wrong on purpose, only for the CDC experiment
)(
  input  logic          clk, rst_n,
  input  logic          wr_en,
  input  logic [AW:0]   rptr_sync, // read pointer after ptr_sync, in the code selected by GRAY
  output logic          wr_full,   // registered
  output logic          wr_ok,     // write accepted: wr_en && !wr_full
  output logic [AW-1:0] addr,      // memory address of the next write
  output logic [AW:0]   wptr       // registered pointer that crosses to rd_clk
);
  logic [AW:0] bin, bin_next, ptr_next;
  logic        full_next;

  assign wr_ok    = wr_en && !wr_full;
  assign addr     = bin[AW-1:0];
  assign bin_next = bin + {{AW{1'b0}}, wr_ok};

  generate
    if (GRAY != 0) begin : g_gray
      assign ptr_next  = (bin_next >> 1) ^ bin_next;
      assign full_next = (ptr_next == {~rptr_sync[AW:AW-1], rptr_sync[AW-2:0]});
    end else begin : g_bin
      assign ptr_next  = bin_next;
      assign full_next = (ptr_next == {~rptr_sync[AW], rptr_sync[AW-1:0]});
    end
  endgenerate

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bin     <= '0;
      wptr    <= '0;
      wr_full <= 1'b0;
    end else begin
      bin     <= bin_next;
      wptr    <= ptr_next;
      wr_full <= full_next;
    end
  end
endmodule
