// rd_ctrl: read pointer, empty flag and rd_valid, rd_clk domain only.
// REQ-02, REQ-05, REQ-06, REQ-08, REQ-10 (SPEC section 4).
module rd_ctrl #(
  parameter int AW   = 4,
  parameter int GRAY = 1           // see wr_ctrl
)(
  input  logic          clk, rst_n,
  input  logic          rd_en,
  input  logic [AW:0]   wptr_sync, // write pointer after ptr_sync
  output logic          rd_empty,  // registered, 1 after reset
  output logic          rd_ok,     // read accepted: rd_en && !rd_empty
  output logic          rd_valid,  // one cycle after rd_ok, together with rd_data
  output logic [AW-1:0] addr,
  output logic [AW:0]   rptr       // registered pointer that crosses to wr_clk
);
  logic [AW:0] bin, bin_next, ptr_next;
  logic        empty_next;

  assign rd_ok      = rd_en && !rd_empty;
  assign addr       = bin[AW-1:0];
  assign bin_next   = bin + {{AW{1'b0}}, rd_ok};
  assign ptr_next   = (GRAY != 0) ? ((bin_next >> 1) ^ bin_next) : bin_next;
  assign empty_next = (ptr_next == wptr_sync);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bin      <= '0;
      rptr     <= '0;
      rd_empty <= 1'b1;
      rd_valid <= 1'b0;
    end else begin
      bin      <= bin_next;
      rptr     <= ptr_next;
      rd_empty <= empty_next;
      rd_valid <= rd_ok;
    end
  end
endmodule
