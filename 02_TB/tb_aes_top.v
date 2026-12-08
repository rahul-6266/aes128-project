// Top-level testbench for aes_top.v
// Uses the real NIST AES-128 test vector:
//   Plaintext  : 00112233445566778899aabbccddeeff
//   Key        : 000102030405060708090a0b0c0d0e0f
//   Ciphertext : 69c4e0d86a7b0430d8cdb78070b4c55a
// Tests full encryption, then full decryption of the resulting ciphertext,
// confirming the original plaintext is recovered.
//
// Stimulus timing note (revision for cross-simulator robustness):
//   All stimulus is applied, and all outputs are sampled, on the FALLING
//   edge of clk (@(negedge clk)). The DUT registers update on the rising
//   edge, so every input is stable for half a period before the DUT samples
//   it and no testbench assignment races a DUT register update. The original
//   version changed rst/start immediately after @(posedge clk),
//   which made the result depend on the simulator's event ordering (it passed
//   in Vivado XSIM but not in Icarus Verilog). The RTL is unchanged.

`timescale 1ns / 1ps

module tb_aes_top;

    reg         clk;
    reg         rst;
    reg         start;
    reg         mode;
    reg  [127:0] data_in;
    reg  [127:0] key_in;
    wire [127:0] data_out;
    wire        done;

    integer errors;
    integer timeout_count;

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

    // 10 ns clock period
    initial clk = 1'b0;
    always #5 clk = ~clk;

    localparam [127:0] PLAINTEXT  = 128'h00112233445566778899aabbccddeeff;
    localparam [127:0] AES_KEY    = 128'h000102030405060708090a0b0c0d0e0f;
    localparam [127:0] CIPHERTEXT = 128'h69c4e0d86a7b0430d8cdb78070b4c55a;

    task wait_for_done;
        begin
            timeout_count = 0;
            while (!done && timeout_count < 200) begin
                @(negedge clk);
                timeout_count = timeout_count + 1;
            end
            if (timeout_count >= 200) begin
                $display("FAIL: TIMEOUT waiting for done signal");
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;

        // ---------------- Reset ----------------
        rst   = 1'b1;
        start = 1'b0;
        mode  = 1'b0;
        data_in = 128'd0;
        key_in  = 128'd0;
        @(negedge clk);
        @(negedge clk);
        rst = 1'b0;
        @(negedge clk);

        // ---------------- ENCRYPTION TEST ----------------
        mode    = 1'b0;             // encrypt
        data_in = PLAINTEXT;
        key_in  = AES_KEY;
        start   = 1'b1;
        @(negedge clk);
        start   = 1'b0;

        wait_for_done;

        if (data_out === CIPHERTEXT) begin
            $display("PASS: Encryption matches NIST test vector");
            $display("      plaintext  = %h", PLAINTEXT);
            $display("      ciphertext = %h", data_out);
        end else begin
            $display("FAIL: Encryption mismatch");
            $display("      got      = %h", data_out);
            $display("      expected = %h", CIPHERTEXT);
            errors = errors + 1;
        end

        // ---------------- Reset before next operation ----------------
        rst = 1'b1;
        @(negedge clk);
        rst = 1'b0;
        @(negedge clk);

        // ---------------- DECRYPTION TEST ----------------
        mode    = 1'b1;             // decrypt
        data_in = CIPHERTEXT;
        key_in  = AES_KEY;
        start   = 1'b1;
        @(negedge clk);
        start   = 1'b0;

        wait_for_done;

        if (data_out === PLAINTEXT) begin
            $display("PASS: Decryption recovers original plaintext");
            $display("      ciphertext = %h", CIPHERTEXT);
            $display("      plaintext  = %h", data_out);
        end else begin
            $display("FAIL: Decryption mismatch");
            $display("      got      = %h", data_out);
            $display("      expected = %h", PLAINTEXT);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("\n=== ALL AES_TOP TESTS PASSED (full encrypt + decrypt, NIST vector) ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
