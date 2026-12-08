# ---------------------------------------------------------------------------
# Creates a Vivado GUI project containing the RTL, all testbenches and the
# timing constraint, with aes_serial_wrapper as the synthesis top and
# tb_aes_top as the default simulation top.
#
# Usage (from the project root):
#     vivado -mode batch -source 04_SCRIPTS/vivado_create_project.tcl
# then open vivado_project/aes128.xpr in the Vivado GUI.
# To simulate another testbench, change the simulation top in the Tcl Console:
#     set_property top tb_key_expansion [get_filesets sim_1]
#     launch_simulation
# ---------------------------------------------------------------------------
set root [file normalize [file join [file dirname [info script]] ..]]

create_project aes128 [file join $root vivado_project] -part xc7a35tcpg236-1 -force
add_files -norecurse [glob [file join $root 01_RTL *.v]]
add_files -fileset constrs_1 -norecurse [file join $root 03_CONSTRAINTS aes_basys3_timing.xdc]
add_files -fileset sim_1 -norecurse [glob [file join $root 02_TB *.v]]

set_property top aes_serial_wrapper [current_fileset]
set_property top tb_aes_top [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project created: [file join $root vivado_project aes128.xpr]"
