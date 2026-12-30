// tb_cdc_skew: C11, the CDC experiment (SPEC section 7). Random traffic, two independent checks:
//   data check    : bytes read = bytes written, in order (black box)
//   pointer check : synchronized write pointer never runs ahead of the real one and never moves backward (white box)
// Counts errors instead of calling $fatal so cdc_exp.sh always receives the RESULT line.
`timescale 1ps/1ps
`include "check.svh"
module tb_cdc_skew #(
  parameter int GRAY = 1
);
  int errors = 0, pointer_errors = 0, data_errors = 0, words = 0;
  logic       arst_n = 1'b0;
  logic       wr_clk = 1'b0, wr_en = 1'b0, wr_full;
  logic [7:0] wr_data = '0;
  logic       rd_clk = 1'b0, rd_en = 1'b0, rd_empty, rd_valid;
  logic [7:0] rd_data;

  int tw = 10_000, tr;
  bit sb_en = 1'b0;
  int wr_total = 0;
  int prev_wptr_bin = 0;
  bit has_prev_wptr = 1'b0;

  async_fifo #(.GRAY(GRAY)) dut (.*);

  initial forever begin #(tw/2); wr_clk = ~wr_clk; end
  initial begin
    int phase;
    tr    = $urandom_range(6_000, 25_000);
    phase = $urandom_range(1, 9_999);
    #(phase);
    forever begin #(tr/2); rd_clk = ~rd_clk; end
  end

  function automatic int gray2bin5(input logic [4:0] g);
    logic [4:0] b;
    b[4] = g[4];
    b[3] = b[4] ^ g[3];
    b[2] = b[3] ^ g[2];
    b[1] = b[2] ^ g[1];
    b[0] = b[1] ^ g[0];
    return int'(b);
  endfunction

  logic [7:0] model[$];

  // Write monitor
  always @(posedge wr_clk) begin
    if (sb_en && arst_n && wr_en && !wr_full) begin
      model.push_back(wr_data);
      wr_total++;
    end
  end

  // Read data monitor + pointer monotonicity/bounds monitor
  always @(posedge rd_clk) begin
    if (sb_en && arst_n) begin
      int now_bin, lag, step;
      #1;
      // Data check
      if (rd_valid) begin
        words++;
        if (model.size() == 0) begin
          data_errors++;
        end else begin
          logic [7:0] exp_d = model.pop_front();
          if (rd_data !== exp_d) data_errors++;
        end
      end
      // Pointer check
      now_bin = (GRAY != 0) ? gray2bin5(dut.wptr_sync) : int'(dut.wptr_sync);
      lag = (wr_total - now_bin) & 31;
      if (lag > 16) pointer_errors++;
      if (has_prev_wptr) begin
        step = (now_bin - prev_wptr_bin) & 31;
        if (step > 16) pointer_errors++;
      end
      prev_wptr_bin = now_bin;
      has_prev_wptr = 1'b1;
    end
  end

  initial begin
    #100_000 arst_n = 1'b1;
    fork
      begin repeat (5) @(posedge wr_clk); end
      begin repeat (5) @(posedge rd_clk); end
    join
    sb_en = 1'b1;

    // Run ~12 microseconds of bursty traffic changing rates every 1 us
    fork
      begin
        int wp;
        for (int seg = 0; seg < 12; seg++) begin
          wp = (seg % 2 == 0) ? 90 : 20;
          for (int k = 0; k < 100; k++) begin
            @(negedge wr_clk);
            wr_en   = ($urandom_range(0, 99) < wp);
            wr_data = 8'($urandom);
          end
        end
        @(negedge wr_clk); wr_en = 1'b0;
      end
      begin
        int rp;
        for (int seg = 0; seg < 12; seg++) begin
          rp = (seg % 2 == 0) ? 20 : 90;
          for (int k = 0; k < 80; k++) begin
            @(negedge rd_clk);
            rd_en = ($urandom_range(0, 99) < rp);
          end
        end
        @(negedge rd_clk); rd_en = 1'b0;
      end
    join

    // Drain remaining entries
    repeat (10) @(posedge rd_clk);
    for (int k = 0; k < 40 && !rd_empty; k++) begin
      @(negedge rd_clk); rd_en = 1'b1;
      @(posedge rd_clk);
    end
    @(negedge rd_clk); rd_en = 1'b0;
    repeat (4) @(posedge rd_clk);
    if (model.size() != 0) data_errors += model.size();

    $display("RESULT pointer_errors=%0d data_errors=%0d words=%0d", pointer_errors, data_errors, words);
    `CHECK("pointer_check", 0, pointer_errors)
    `CHECK("data_check", 0, data_errors)
    `TB_DONE
  end

  initial begin #500_000_000; $fatal(1, "FAIL timeout"); end
endmodule
