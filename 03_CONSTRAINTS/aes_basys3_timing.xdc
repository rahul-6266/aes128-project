## ---------------------------------------------------------------------------
## AES-128 core - timing constraint for Basys3 (xc7a35tcpg236-1)
## Top-level module: aes_serial_wrapper
##
## This is the constraint used for the post-synthesis results in Chapter 6 of
## the report: a single 100 MHz (10.000 ns) clock on the port "clk".
##
## Pin assignment (PACKAGE_PIN / IOSTANDARD) is intentionally NOT included:
## the report covers synthesis only, and the 71-port serial interface was not
## mapped to Basys3 board pins (report Sections 1.4 and 6.4). Implementation
## and write_bitstream will stop with unconstrained-I/O DRC errors until a
## board-level pin map (for example through a UART front end) is added.
## ---------------------------------------------------------------------------

create_clock -period 10.000 -name sys_clk -waveform {0.000 5.000} [get_ports clk]

## Example only (the Basys3 100 MHz oscillator is on pin W5), left commented out:
# set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports clk]

set_load 5.000 [all_outputs]
set_property LOAD 5 [get_ports done]
set_property LOAD 5 [get_ports {word_out[0]}]
set_property LOAD 5 [get_ports {word_out[10]}]
set_property LOAD 5 [get_ports {word_out[11]}]
set_property LOAD 5 [get_ports {word_out[12]}]
set_property LOAD 5 [get_ports {word_out[13]}]
set_property LOAD 5 [get_ports {word_out[14]}]
set_property LOAD 5 [get_ports {word_out[15]}]
set_property LOAD 5 [get_ports {word_out[16]}]
set_property LOAD 5 [get_ports {word_out[17]}]
set_property LOAD 5 [get_ports {word_out[18]}]
set_property LOAD 5 [get_ports {word_out[19]}]
set_property LOAD 5 [get_ports {word_out[1]}]
set_property LOAD 5 [get_ports {word_out[20]}]
set_property LOAD 5 [get_ports {word_out[21]}]
set_property LOAD 5 [get_ports {word_out[22]}]
set_property LOAD 5 [get_ports {word_out[23]}]
set_property LOAD 5 [get_ports {word_out[24]}]
set_property LOAD 5 [get_ports {word_out[25]}]
set_property LOAD 5 [get_ports {word_out[26]}]
set_property LOAD 5 [get_ports {word_out[27]}]
set_property LOAD 5 [get_ports {word_out[28]}]
set_property LOAD 5 [get_ports {word_out[29]}]
set_property LOAD 5 [get_ports {word_out[2]}]
set_property LOAD 5 [get_ports {word_out[30]}]
set_property LOAD 5 [get_ports {word_out[31]}]
set_property LOAD 5 [get_ports {word_out[3]}]
set_property LOAD 5 [get_ports {word_out[4]}]
set_property LOAD 5 [get_ports {word_out[5]}]
set_property LOAD 5 [get_ports {word_out[6]}]
set_property LOAD 5 [get_ports {word_out[7]}]
set_property LOAD 5 [get_ports {word_out[8]}]
set_property LOAD 5 [get_ports {word_out[9]}]
set_property LOAD 5 [get_ports word_out_valid]
