# async_fifo.sdc: dual-clock constraints for async_fifo (sky130_fd_sc_hd, pre-layout).
# scripts/sta_cdc.tcl sets wr_period and rd_period (ns) before sourcing this file.
create_clock -name wr_clk -period $wr_period [get_ports wr_clk]
create_clock -name rd_clk -period $rd_period [get_ports rd_clk]

set_clock_uncertainty -setup 0.20 [all_clocks]
set_clock_uncertainty -hold  0.10 [all_clocks]

# Write-domain I/O
set wr_in  [get_ports {wr_en wr_data[*]}]
set wr_out [get_ports {wr_full}]
set_input_delay  -max [expr {0.3 * $wr_period}] -clock wr_clk $wr_in
set_input_delay  -min 0.20                      -clock wr_clk $wr_in
set_input_transition  0.10                                    $wr_in
set_output_delay -max [expr {0.2 * $wr_period}] -clock wr_clk $wr_out
set_output_delay -min 0.00                      -clock wr_clk $wr_out
set_load              0.02                                    $wr_out

# Read-domain I/O
set rd_in  [get_ports {rd_en}]
set rd_out [get_ports {rd_data[*] rd_valid rd_empty}]
set_input_delay  -max [expr {0.3 * $rd_period}] -clock rd_clk $rd_in
set_input_delay  -min 0.20                      -clock rd_clk $rd_in
set_input_transition  0.10                                    $rd_in
set_output_delay -max [expr {0.2 * $rd_period}] -clock rd_clk $rd_out
set_output_delay -min 0.00                      -clock rd_clk $rd_out
set_load              0.02                                    $rd_out

# Asynchronous global reset (synchronized by reset_sync in each domain).
# Keep input_delay so OpenSTA check_setup does not flag arst_n as unconstrained.
set_input_delay -max 0.00 -clock wr_clk [get_ports arst_n]
set_input_delay -min 0.00 -clock wr_clk [get_ports arst_n]
set_input_transition 0.10               [get_ports arst_n]
set_false_path -from [get_ports arst_n]

# Step C CDC constraint: bound every cross-domain path to ONE source-clock period.
# Matches tb_cdc_skew finding: Gray pointers remain 30/30 safe while skew < T_src, failing at >= T_src.
# Do NOT combine with `set_clock_groups -asynchronous` (it silently overrides set_max_delay!).
set_max_delay -ignore_clock_latency -from [get_clocks wr_clk] -to [get_clocks rd_clk] $wr_period
set_max_delay -ignore_clock_latency -from [get_clocks rd_clk] -to [get_clocks wr_clk] $rd_period
set_false_path -hold -from [get_clocks wr_clk] -to [get_clocks rd_clk]
set_false_path -hold -from [get_clocks rd_clk] -to [get_clocks wr_clk]
