// Testbench for aes_serial_wrapper.v
// Loads the real NIST AES-128 test vector through the NARROW serial
// interface (4 key words + 4 data words, one at a time), then reads the
// 4-word serial output and checks it against the expected result.
// Confirms the serial wrapper correctly drives the already-verified
// aes_top core, for both encryption and decryption.
//
// Stimulus timing note (revision for cross-simulator robustness):
//   All stimulus is applied, and all outputs are sampled, on the FALLING
//   edge of clk (@(negedge clk)). The DUT registers update on the rising
//   edge, so every input is stable for half a period before the DUT samples
//   it and no testbench assignment races a DUT register update. The original
//   version changed rst/start/word_in_valid immediately after @(posedge clk),
//   which made the result depend on the simulator's event ordering (it passed
//   in Vivado XSIM but not in Icarus Verilog). The RTL is unchanged.

`timescale 1ns / 1ps

module tb_aes_serial_wrapper;

    reg         clk, rst, start, mode;
    reg  [31:0] word_in;
    reg         word_in_valid;
    wire [31:0] word_out;
    wire        word_out_valid;
    wire        done;

    integer errors;
    integer timeout_count;
    integer out_idx;
    reg [127:0] captured;

    aes_serial_wrapper uut (
        .clk(clk), .rst(rst), .start(start), .mode(mode),
        .word_in(word_in), .word_in_valid(word_in_valid),
        .word_out(word_out), .word_out_valid(word_out_valid),
        .done(done)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // NIST AES-128 test vector, split into 32-bit words
    localparam [31:0] K0 = 32'h00010203, K1 = 32'h04050607, K2 = 32'h08090a0b, K3 = 32'h0c0d0e0f;
    localparam [31:0] P0 = 32'h00112233, P1 = 32'h44556677, P2 = 32'h8899aabb, P3 = 32'hccddeeff;
    localparam [31:0] C0 = 32'h69c4e0d8, C1 = 32'h6a7b0430, C2 = 32'hd8cdb780, C3 = 32'h70b4c55a;

    task send_word;
        input [31:0] w;
        begin
            word_in       = w;
            word_in_valid = 1'b1;
            @(negedge clk);
            word_in_valid = 1'b0;
        end
    endtask

    task capture_output;
        begin
            out_idx = 0;
            captured = 128'd0;
            timeout_count = 0;
            while (!done && timeout_count < 200) begin
                @(negedge clk);
                if (word_out_valid) begin
                    case (out_idx)
                        0: captured[127:96] = word_out;
                        1: captured[95:64]  = word_out;
                        2: captured[63:32]  = word_out;
                        3: captured[31:0]   = word_out;
                    endcase
                    out_idx = out_idx + 1;
                end
                timeout_count = timeout_count + 1;
            end
            if (timeout_count >= 200) begin
                $display("FAIL: TIMEOUT waiting for done");
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        rst = 1'b1; start = 1'b0; mode = 1'b0;
        word_in = 32'd0; word_in_valid = 1'b0;
        @(negedge clk); @(negedge clk);
        rst = 1'b0;
        @(negedge clk);

        // ---------------- ENCRYPTION via serial interface ----------------
        mode  = 1'b0;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        send_word(K0); send_word(K1); send_word(K2); send_word(K3);
        send_word(P0); send_word(P1); send_word(P2); send_word(P3);

        capture_output;

        if (captured === {C0, C1, C2, C3}) begin
            $display("PASS: Serial-wrapper encryption matches NIST test vector");
            $display("      got = %h", captured);
        end else begin
            $display("FAIL: Serial-wrapper encryption mismatch");
            $display("      got      = %h", captured);
            $display("      expected = %h", {C0, C1, C2, C3});
            errors = errors + 1;
        end

        // ---------------- Reset before next operation ----------------
        rst = 1'b1;
        @(negedge clk);
        rst = 1'b0;
        @(negedge clk);

        // ---------------- DECRYPTION via serial interface ----------------
        mode  = 1'b1;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        send_word(K0); send_word(K1); send_word(K2); send_word(K3);
        send_word(C0); send_word(C1); send_word(C2); send_word(C3);

        capture_output;

        if (captured === {P0, P1, P2, P3}) begin
            $display("PASS: Serial-wrapper decryption recovers original plaintext");
            $display("      got = %h", captured);
        end else begin
            $display("FAIL: Serial-wrapper decryption mismatch");
            $display("      got      = %h", captured);
            $display("      expected = %h", {P0, P1, P2, P3});
            errors = errors + 1;
        end

        if (errors == 0)
            $display("\n=== ALL SERIAL_WRAPPER TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
