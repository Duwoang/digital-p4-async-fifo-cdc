// reset_sync: asynchronous assert, synchronous release. REQ-09 (SPEC section 5). One instance per clock domain.
module reset_sync (
  input  logic clk,
  input  logic arst_n,     // global reset, asynchronous, active-low
  output logic rst_n       // LOW at once when arst_n falls; HIGH after 2 rising edges of clk once arst_n is HIGH
);
  logic ff1, ff2;

  always_ff @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      ff1 <= 1'b0;
      ff2 <= 1'b0;
    end else begin
      ff1 <= 1'b1;
      ff2 <= ff1;
    end
  end

  assign rst_n = ff2;
endmodule
