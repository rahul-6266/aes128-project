// Testbench for sbox.v and inv_sbox.v
// Checks against known values from the FIPS-197 Appendix B worked example
// Also checks that sbox and inv_sbox are true inverses of each other

`timescale 1ns / 1ps

module tb_sbox;

    reg  [7:0] in_val;
    wire [7:0] sbox_out;
    wire [7:0] inv_sbox_out;
    wire [7:0] roundtrip_out;
    integer errors;
    integer i;

    sbox uut_sbox (
        .in(in_val),
        .out(sbox_out)
    );

    inv_sbox uut_inv_sbox (
        .in(sbox_out),
        .out(roundtrip_out)
    );

    task check;
        input [7:0] test_in;
        input [7:0] expected;
        begin
            in_val = test_in;
            #10;
            if (sbox_out === expected) begin
                $display("PASS: sbox(0x%02h) = 0x%02h", test_in, sbox_out);
            end else begin
                $display("FAIL: sbox(0x%02h) = 0x%02h  (expected 0x%02h)", test_in, sbox_out, expected);
                errors = errors + 1;
            end
            // check roundtrip: inv_sbox(sbox(x)) must equal x
            if (roundtrip_out !== test_in) begin
                $display("FAIL: roundtrip mismatch for 0x%02h -> got 0x%02h", test_in, roundtrip_out);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;

        // FIPS-197 Appendix B known values (SubBytes step of round 1)
        check(8'h19, 8'hd4);
        check(8'ha0, 8'he0);
        check(8'h9a, 8'hb8);
        check(8'he9, 8'h1e);
        check(8'h3d, 8'h27);
        check(8'hf4, 8'hbf);
        check(8'hc6, 8'hb4);
        check(8'hf8, 8'h41);
        check(8'h00, 8'h63);
        check(8'hff, 8'h16);

        // full roundtrip sweep across all 256 values (checks inv_sbox is a true inverse)
        for (i = 0; i < 256; i = i + 1) begin
            in_val = i[7:0];
            #10;
            if (roundtrip_out !== i[7:0]) begin
                $display("FAIL: full sweep roundtrip mismatch at 0x%02h", i);
                errors = errors + 1;
            end
        end
        $display("Full 256-value roundtrip sweep complete.");

        if (errors == 0)
            $display("\n=== ALL SBOX TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
