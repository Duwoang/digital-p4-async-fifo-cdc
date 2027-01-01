# Run by OpenSTA: LIB=... NET=... WR=... RD=... sta -exit scripts/sta_cdc.tcl
read_liberty $::env(LIB)
read_verilog $::env(NET)
link_design async_fifo
set wr_period $::env(WR)
set rd_period $::env(RD)
source constraints/async_fifo.sdc
puts "== check_setup"
check_setup -verbose
puts "== end check_setup"
foreach {a b} {wr_clk wr_clk rd_clk rd_clk wr_clk rd_clk rd_clk wr_clk} {
  foreach d {max min} {
    puts "GROUP $a -> $b $d"
    report_checks -path_delay $d -from [get_clocks $a] -to [get_clocks $b] -digits 3
  }
}
