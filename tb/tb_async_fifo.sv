// tb_async_fifo: C01-C10. Function and flags for several clock ratios.
//   for each rd_clk period (same as wr_clk, 2x faster, 2x slower, not a multiple): reset, fill, drain, random traffic
`timescale 1ps/1ps
`include "check.svh"
module tb_async_fifo;
  int errors = 0;
  logic       arst_n = 1'b0;
  logic       wr_clk = 1'b0, wr_en = 1'b0, wr_full;
  logic [7:0] wr_data = '0;
  logic       rd_clk = 1'b0, rd_en = 1'b0, rd_empty, rd_valid;
  logic [7:0] rd_data;

  int tw = 10_000, tr = 10_000;   // clock periods in ps
  bit sb_en = 1'b0;

  async_fifo dut (.*);

  initial forever begin #(tw/2); wr_clk = ~wr_clk; end
  initial begin #1300; forever begin #(tr/2); rd_clk = ~rd_clk; end end

  logic [7:0] model[$];

  // Write monitor
  always @(posedge wr_clk) begin
    if (sb_en && arst_n && wr_en && !wr_full) begin
      model.push_back(wr_data);
    end
  end

  // Read monitor (sample #1 after posedge because rd_valid / rd_data are registered)
  always @(posedge rd_clk) begin
    if (sb_en && arst_n) begin
      #1;
      if (rd_valid) begin
        if (model.size() == 0) begin
          $display("FAIL sb_underflow got=%02h @%0t", rd_data, $time);
          errors++;
        end else begin
          logic [7:0] exp_d = model.pop_front();
          if (rd_data !== exp_d) begin
            $display("FAIL sb_mismatch exp=%02h got=%02h @%0t", exp_d, rd_data, $time);
            errors++;
          end
        end
      end
    end
  end

  task automatic do_reset();
    sb_en  = 1'b0;
    wr_en  = 1'b0;
    rd_en  = 1'b0;
    arst_n = 1'b0;
    repeat (4) @(posedge wr_clk);
    repeat (4) @(posedge rd_clk);
    @(negedge wr_clk);
    arst_n = 1'b1;
    // Wait at least 4 rising edges of BOTH clocks after release (SPEC section 5)
    fork
      begin repeat (5) @(posedge wr_clk); end
      begin repeat (5) @(posedge rd_clk); end
    join
    model.delete();
    sb_en = 1'b1;
  endtask

  task automatic run_ratio(input int r_ps, input string tag);
    int wr_cnt, rd_cnt;
    tr = r_ps;
    do_reset();

    // C01: after reset
    `CHECK({tag, "_C01_empty"}, 1'b1, rd_empty)
    `CHECK({tag, "_C01_full"},  1'b0, wr_full)
    `CHECK({tag, "_C01_valid"}, 1'b0, rd_valid)

    // C02: single byte write -> wait for rd_empty=0 -> read 1 byte
    @(negedge wr_clk); wr_data = 8'hA5; wr_en = 1'b1;
    @(posedge wr_clk); @(negedge wr_clk); wr_en = 1'b0;
    while (rd_empty) @(posedge rd_clk);
    @(negedge rd_clk); rd_en = 1'b1;
    @(posedge rd_clk); #1;
    `CHECK({tag, "_C02_valid"}, 1'b1, rd_valid)
    `CHECK({tag, "_C02_data"},  8'hA5, rd_data)
    @(negedge rd_clk); rd_en = 1'b0;
    repeat (4) @(posedge rd_clk);
    `CHECK({tag, "_C02_empty_again"}, 1'b1, rd_empty)

    // C03: fill 16 bytes, then try writing 2 more (must stay full & refused)
    do_reset();
    for (int i = 0; i < 16; i++) begin
      @(negedge wr_clk); wr_data = 8'('h20 + i); wr_en = 1'b1;
      @(posedge wr_clk);
    end
    @(negedge wr_clk); wr_en = 1'b0;
    #1;
    `CHECK({tag, "_C03_full_after_16"}, 1'b1, wr_full)
    @(negedge wr_clk); wr_data = 8'hEE; wr_en = 1'b1;
    repeat (2) @(posedge wr_clk);
    @(negedge wr_clk); wr_en = 1'b0;
    `CHECK({tag, "_C03_sb_size_16"}, 16, model.size())

    // C04: wait for write pointer to sync across, drain all 16, try reading empty
    repeat (6) @(posedge rd_clk);
    rd_cnt = 0;
    while (!rd_empty && rd_cnt < 20) begin
      @(negedge rd_clk);
      if (!rd_empty) begin
        rd_en = 1'b1;
        @(posedge rd_clk);
        #1;
        if (rd_valid) rd_cnt++;
      end
    end
    @(negedge rd_clk); rd_en = 1'b0;
    `CHECK({tag, "_C04_drained_16"}, 16, rd_cnt)
    repeat (2) @(posedge rd_clk);
    `CHECK({tag, "_C04_empty"}, 1'b1, rd_empty)
    @(negedge rd_clk); rd_en = 1'b1;
    repeat (2) @(posedge rd_clk);
    @(negedge rd_clk); rd_en = 1'b0;
    `CHECK({tag, "_C04_sb_empty"}, 0, model.size())

    // C05-C08: bursty random traffic (>= 200 words per ratio)
    wr_cnt = 0;
    fork
      begin
        int wp = 80;
        for (int k = 0; k < 450; k++) begin
          if ((k % 60) == 0) wp = (wp == 80) ? 25 : 80;
          @(negedge wr_clk);
          wr_en   = ($urandom_range(0, 99) < wp);
          wr_data = 8'($urandom);
          if (wr_en && !wr_full) wr_cnt++;
        end
        @(negedge wr_clk); wr_en = 1'b0;
      end
      begin
        int rp = 30;
        for (int k = 0; k < 550; k++) begin
          if ((k % 60) == 0) rp = (rp == 30) ? 85 : 30;
          @(negedge rd_clk);
          rd_en = ($urandom_range(0, 99) < rp);
        end
        @(negedge rd_clk); rd_en = 1'b0;
      end
    join
    // Drain remaining words
    repeat (8) @(posedge rd_clk);
    while (!rd_empty) begin
      @(negedge rd_clk); rd_en = 1'b1;
      @(posedge rd_clk);
    end
    @(negedge rd_clk); rd_en = 1'b0;
    repeat (4) @(posedge rd_clk);
    `CHECK({tag, "_drained_sb_empty"}, 0, model.size())
  endtask

  initial begin
`ifdef WAVE
    $dumpfile("wave.vcd"); $dumpvars(0, tb_async_fifo);
`endif
    run_ratio(10_000, "R1x_eq");    // C05: equal period, shifted phase
    run_ratio(5_000,  "R2x_fast");  // C06: rd_clk 2x faster
    run_ratio(20_000, "R2x_slow");  // C07: rd_clk 2x slower
    run_ratio(13_700, "R_nonint");  // C08: non-multiple ratio

    // C09: reset in middle of traffic
    tr = 10_000;
    do_reset();
    for (int i = 0; i < 6; i++) begin
      @(negedge wr_clk); wr_data = 8'('hD0 + i); wr_en = 1'b1;
      @(posedge wr_clk);
    end
    @(negedge wr_clk); wr_en = 1'b0;
    do_reset();
    `CHECK("C09_empty_after_mid_rst", 1'b1, rd_empty)
    `CHECK("C09_full_after_mid_rst",  1'b0, wr_full)
    @(negedge wr_clk); wr_data = 8'h7E; wr_en = 1'b1;
    @(posedge wr_clk); @(negedge wr_clk); wr_en = 1'b0;
    while (rd_empty) @(posedge rd_clk);
    @(negedge rd_clk); rd_en = 1'b1;
    @(posedge rd_clk); #1;
    `CHECK("C09_new_data_ok", 8'h7E, rd_data)
    @(negedge rd_clk); rd_en = 1'b0;

    // C09b: reset asserts without a clock edge. Fill, then pull arst_n LOW and look before the next edges.
    for (int i = 0; i < 16; i++) begin
      @(negedge wr_clk); wr_data = 8'(i); wr_en = 1'b1;
      @(posedge wr_clk);
    end
    @(negedge wr_clk); wr_en = 1'b0;
    `CHECK("C09b_full_before", 1'b1, wr_full)
    arst_n = 1'b0;
    #100;                       // 0.1 ns, no clock edge in between (wr_clk just fell, rd_clk is 1.3 ns behind)
    `CHECK("C09b_full_cleared_async",  1'b0, wr_full)
    `CHECK("C09b_empty_set_async",     1'b1, rd_empty)

    `TB_DONE
  end

  initial begin #500_000_000; $fatal(1, "FAIL timeout"); end
endmodule
