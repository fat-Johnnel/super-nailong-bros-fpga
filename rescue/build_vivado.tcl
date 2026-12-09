# From the repository root: vivado -mode batch -source rescue/build_vivado.tcl
set src [file dirname [file normalize [info script]]]
set out [file join [file dirname $src] build]
file mkdir $out

foreach name {dragon dragon_controls dragon_pc_input dragon_game dragon_video} {
    read_verilog -sv [file join $src $name.v]
}
read_xdc [file join $src dragon.xdc]
synth_design -top dragon -part xc7a100tcsg324-1 -include_dirs [list $src] -flatten_hierarchy none
create_clock -name clk100 -period 10 [get_ports clk]
create_generated_clock -name pixel_clk -source [get_ports clk] -divide_by 4 [get_pins pixel_buffer/O]
opt_design
place_design
route_design
report_timing_summary -file [file join $out timing.txt]
set critical [get_timing_paths -max_paths 1 -delay_type max]
if {![llength $critical] || [get_property SLACK $critical] < 0} {
    error "Timing did not pass. See build/timing.txt."
}
write_bitstream -force [file join $out dragon.bit]
