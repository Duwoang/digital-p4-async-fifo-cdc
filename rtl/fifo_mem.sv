// fifo_mem: storage, written with wr_clk, read into a register with rd_clk. REQ-03, REQ-10 (SPEC section 3).
// The data bits are not synchronized; SPEC section 6 explains why this is safe.
module fifo_mem #(
  parameter int WIDTH = 8,
  parameter int DEPTH = 16
)(
  input  logic                     wr_clk, wr_ok,
  input  logic [$clog2(DEPTH)-1:0] wr_addr,
  input  logic [WIDTH-1:0]         wr_data,
  input  logic                     rd_clk, rd_ok,
  input  logic [$clog2(DEPTH)-1:0] rd_addr,
  output logic [WIDTH-1:0]         rd_data      // valid in the cycle after rd_ok; no reset
);
  logic [WIDTH-1:0] mem [DEPTH];

  always_ff @(posedge wr_clk) begin
    if (wr_ok)
      mem[wr_addr] <= wr_data;
  end

  always_ff @(posedge rd_clk) begin
    if (rd_ok)
      rd_data <= mem[rd_addr];
  end
endmodule
