// ptr_sync (simulation model, never synthesized): replaces rtl/ptr_sync.sv when SKEW_PS > 0.
// An RTL simulation moves all bits of a bus at the same instant. On silicon every bit has its own wire delay, and a bit
// that changes close to the sampling edge can be captured one cycle early or late. This model delays every change of
// every bit by its own random 0 .. SKEW_PS, then uses the normal two flip-flops.
// It does not model metastability itself, only its visible effect: old and new bits mixed in one sample.
`timescale 1ps/1ps
`ifndef SKEW_PS
  `define SKEW_PS 0
`endif
module ptr_sync #(
  parameter int W = 5
)(
  input  logic         clk,
  input  logic         rst_n,
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);
  logic [W-1:0] d_wire = '0, ff1;
  for (genvar i = 0; i < W; i++) begin : g_bit
    always @(d[i]) begin
      automatic int dly = $urandom_range(0, `SKEW_PS);   // a variable: 5.020 rejects $urandom_range inside #( )
      d_wire[i] <= #(dly) d[i];
    end
  end
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) {q, ff1} <= '0;
    else        {q, ff1} <= {ff1, d_wire};
endmodule
