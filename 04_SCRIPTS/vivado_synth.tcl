# ---------------------------------------------------------------------------
# Non-project-mode synthesis of the AES-128 design for Basys3 (xc7a35tcpg236-1)
# Reproduces the post-synthesis utilization, timing and power reports used in
# Chapter 6 of the report.
#
# Usage (from the project root):
#     vivado -mode batch -source 04_SCRIPTS/vivado_synth.tcl
# Reports are written to reports/.
# ---------------------------------------------------------------------------
set root [file normalize [file join [file dirname [info script]] ..]]
set out  [file join $root reports]
file mkdir $out

read_verilog [glob [file join $root 01_RTL *.v]]
read_xdc     [file join $root 03_CONSTRAINTS aes_basys3_timing.xdc]

synth_design -top aes_serial_wrapper -part xc7a35tcpg236-1

report_utilization                -file [file join $out utilization.rpt]
report_utilization -hierarchical  -file [file join $out utilization_hierarchical.rpt]
report_timing_summary             -file [file join $out timing_summary.rpt]
report_clocks                     -file [file join $out clocks.rpt]
report_clock_interaction          -file [file join $out clock_interaction.rpt]
report_power                      -file [file join $out power.rpt]
write_checkpoint -force [file join $out aes_serial_wrapper_synth.dcp]

puts "Synthesis finished. Reports are in $out"
