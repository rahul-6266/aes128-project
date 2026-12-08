// Interactive testbench for aes_top.v
// Unlike the other testbenches, this one applies NO automatic stimulus.
// It only generates the clock and instantiates the DUT, so you can drive
// real plaintext/key values live from the Tcl Console using `set_value` and
// `run`, and watch the actual verified hardware encrypt/decrypt in
// real time during a demo.
//
// See 04_SCRIPTS/interactive_demo_commands.tcl for the exact Tcl Console
// commands (set_value / run / get_value) to type.

`timescale 1ns / 1ps

module tb_aes_interactive;

    reg         clk;
    reg         rst;
    reg         start;
    reg         mode;
    reg  [127:0] data_in;
    reg  [127:0] key_in;
    wire [127:0] data_out;
    wire        done;

    aes_top uut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .mode(mode),
        .data_in(data_in),
        .key_in(key_in),
        .data_out(data_out),
        .done(done)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Sensible defaults; all of these can be overridden live via the
    // Tcl Console using `set_value` before/after the simulation starts.
    initial begin
        rst     = 1'b1;
        start   = 1'b0;
        mode    = 1'b0;
        data_in = 128'd0;
        key_in  = 128'd0;
    end

endmodule
