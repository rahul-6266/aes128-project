// Testbench for key_expansion.v
// Verifies the on-the-fly key expansion against the FIPS-197 Appendix A.1
// key schedule test vector (key = 000102030405060708090a0b0c0d0e0f).
// Checks ALL 11 round keys in the FORWARD direction (round 0 -> round 10),
// then checks ALL 11 round keys again in the BACKWARD direction
// (round 10 -> round 0), confirming the same hardware correctly reverses itself.

`timescale 1ns / 1ps

module tb_key_expansion;

    reg  [127:0] current_key;
    reg  [3:0]   round_num;
    reg          direction;
    wire [127:0] key_out;
    integer errors;
    integer i;

    reg [127:0] expected [0:10];

    key_expansion uut (
        .key_in(current_key),
        .round_num(round_num),
        .direction(direction),
        .key_out(key_out)
    );

    initial begin
        // FIPS-197 Appendix A.1 key schedule (key = 00010203...0e0f)
        expected[0]  = 128'h000102030405060708090a0b0c0d0e0f;
        expected[1]  = 128'hd6aa74fdd2af72fadaa678f1d6ab76fe;
        expected[2]  = 128'hb692cf0b643dbdf1be9bc5006830b3fe;
        expected[3]  = 128'hb6ff744ed2c2c9bf6c590cbf0469bf41;
        expected[4]  = 128'h47f7f7bc95353e03f96c32bcfd058dfd;
        expected[5]  = 128'h3caaa3e8a99f9deb50f3af57adf622aa;
        expected[6]  = 128'h5e390f7df7a69296a7553dc10aa31f6b;
        expected[7]  = 128'h14f9701ae35fe28c440adf4d4ea9c026;
        expected[8]  = 128'h47438735a41c65b9e016baf4aebf7ad2;
        expected[9]  = 128'h549932d1f08557681093ed9cbe2c974e;
        expected[10] = 128'h13111d7fe3944a17f307a78b4d2b30c5;

        errors = 0;

        // ---------------- FORWARD: round 0 -> round 10 ----------------
        direction   = 1'b0;
        current_key = expected[0];

        for (i = 1; i <= 10; i = i + 1) begin
            round_num = i[3:0];
            #10;
            if (key_out === expected[i]) begin
                $display("PASS: forward round %0d matches FIPS-197", i);
            end else begin
                $display("FAIL: forward round %0d mismatch", i);
                $display("      got      = %h", key_out);
                $display("      expected = %h", expected[i]);
                errors = errors + 1;
            end
            current_key = key_out;
            #1;
        end

        // ---------------- BACKWARD: round 10 -> round 0 ----------------
        direction   = 1'b1;
        current_key = expected[10];

        for (i = 10; i >= 1; i = i - 1) begin
            round_num = i[3:0];
            #10;
            if (key_out === expected[i-1]) begin
                $display("PASS: backward round %0d -> %0d matches FIPS-197", i, i-1);
            end else begin
                $display("FAIL: backward round %0d -> %0d mismatch", i, i-1);
                $display("      got      = %h", key_out);
                $display("      expected = %h", expected[i-1]);
                errors = errors + 1;
            end
            current_key = key_out;
            #1;
        end

        if (errors == 0)
            $display("\n=== ALL KEY_EXPANSION TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
