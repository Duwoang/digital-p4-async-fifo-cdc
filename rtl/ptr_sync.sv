// ptr_sync: two flip-flops per bit, in the clock domain that receives the pointer. REQ-07 (SPEC section 4).
// tb/cdc/ptr_sync.sv is a simulation model with the same module name and ports; keep them identical.
module ptr_sync #(
  parameter int W = 5
)(
  input  logic         clk,     // destination clock
  input  logic         rst_n,   // destination-domain reset, asynchronous assert
  input  logic [W-1:0] d,       // must come straight from flip-flops of the source domain
  output logic [W-1:0] q
);
  logic [W-1:0] ff1, ff2;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ff1 <= '0;
      ff2 <= '0;
    end else begin
      ff1 <= d;
      ff2 <= ff1;
    end
  end

  assign q = ff2;
endmodule
