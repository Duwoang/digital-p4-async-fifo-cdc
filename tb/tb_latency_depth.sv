// tb_latency_depth: C12, C13. Two measurements compared with SPEC section 8:
//   latency: write into an empty FIFO -> time until rd_empty falls, >= 40 phases
//   burst  : longest back-to-back write burst without seeing wr_full (reader always reads, rd_clk = wr_clk / 2)
`timescale 1ps/1ps
`include "check.svh"
module tb_latency_depth;
  int errors = 0;
  logic       arst_n = 1'b0;
  logic       wr_clk = 1'b0, wr_en = 1'b0, wr_full;
  logic [7:0] wr_data = '0;
  logic       rd_clk = 1'b0, rd_en = 1'b0, rd_empty, rd_valid;
  logic [7:0] rd_data;

  int tw = 10_000, tr = 20_000;   // wr=100 MHz (10 ns), rd=50 MHz (20 ns)

  async_fifo dut (.*);

  initial forever begin #(tw/2); wr_clk = ~wr_clk; end
  // shift_rd delays one half-period of rd_clk once, which moves its phase against wr_clk for good.
  // Without it the two clocks (ratio 1:2, same start) would only ever meet in the same two positions.
  int shift_rd = 0;
  initial forever begin
    #(tr/2);
    if (shift_rd != 0) begin
      int s = shift_rd;
      shift_rd = 0;
      #(s);
    end
    rd_clk = ~rd_clk;
  end

  task automatic reset_fifo();
    wr_en = 1'b0; rd_en = 1'b0; arst_n = 1'b0;
    repeat (4) @(posedge wr_clk);
    repeat (4) @(posedge rd_clk);
    @(negedge wr_clk); arst_n = 1'b1;
    fork
      begin repeat (5) @(posedge wr_clk); end
      begin repeat (5) @(posedge rd_clk); end
    join
  endtask

  initial begin
    real min_lat = 1e9, max_lat = 0.0;
    int  min_burst = 999, max_burst = 0;

    // C12: measure empty -> !rd_empty latency across 40 different delays/phases
    for (int i = 0; i < 40; i++) begin
      time t_wr, t_fall;
      real lat_rd;
      shift_rd = 510;   // a new phase for every sample, about 0.5 ns apart
      reset_fifo();     // ends just after a rd_clk edge, so add 0 or 1 wr_clk cycle to reach both halves of rd_clk
      repeat (i % 2) @(negedge wr_clk);
      @(negedge wr_clk);
      wr_data = 8'($urandom);
      wr_en   = 1'b1;
      @(posedge wr_clk);
      t_wr = $time;
      @(negedge wr_clk);
      wr_en = 1'b0;
      @(negedge rd_empty);
      t_fall = $time;
      lat_rd = real'(t_fall - t_wr) / real'(tr);
      if (lat_rd < min_lat) min_lat = lat_rd;
      if (lat_rd > max_lat) max_lat = lat_rd;
    end
    $display("DATA latency rd_clk_periods min=%0.2f max=%0.2f", min_lat, max_lat);
    // SPEC predicts 2..3 rd_clk periods (with exact write/read phase quantization: 2.0 .. 3.0)
    `CHECK("C12_lat_min_ge_2", 1'b1, (min_lat >= 2.0))
    `CHECK("C12_lat_max_le_3_01", 1'b1, (max_lat <= 3.01))

    // C13: longest back-to-back write burst without hitting wr_full while reader reads continuously
    for (int ph = 0; ph < 8; ph++) begin
      int b_ok = 0;
      shift_rd = 1260;  // 8 phases, one full wr_clk period
      for (int blen = 16; blen <= 40; blen++) begin
        bit saw_full;
        reset_fifo();
        saw_full = 1'b0;
        fork
          begin
            @(negedge rd_clk); rd_en = 1'b1;
          end
          begin
            for (int k = 0; k < blen; k++) begin
              @(negedge wr_clk);
              wr_data = 8'(k);
              wr_en   = 1'b1;
              @(posedge wr_clk);
              if (wr_full) saw_full = 1'b1;
            end
            @(negedge wr_clk); wr_en = 1'b0;
          end
        join
        @(negedge rd_clk); rd_en = 1'b0;
        if (!saw_full) b_ok = blen;
        else break;
      end
      if (b_ok < min_burst) min_burst = b_ok;
      if (b_ok > max_burst) max_burst = b_ok;
    end
    $display("DATA burst_no_full wr100_rd50 min=%0d max=%0d", min_burst, max_burst);
    // SPEC section 8 predicts 21 .. 24
    `CHECK("C13_burst_min_ge_21", 1'b1, (min_burst >= 21))
    `CHECK("C13_burst_max_le_24", 1'b1, (max_burst <= 24))

    `TB_DONE
  end

  initial begin #2_000_000_000; $fatal(1, "FAIL timeout"); end
endmodule
