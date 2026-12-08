// Testbench for gf_mult.v
// Checks against FIPS-197 Section 4.2 worked example and basic identities
// Self-checking: prints PASS/FAIL, no manual waveform reading needed

`timescale 1ns / 1ps

module tb_gf_mult;

    reg  [7:0] a, b;
    wire [7:0] product;
    integer errors;

    gf_mult uut (
        .a(a),
        .b(b),
        .product(product)
    );

    task check;
        input [7:0] in_a;
        input [7:0] in_b;
        input [7:0] expected;
        begin
            a = in_a;
            b = in_b;
            #10; // allow combinational logic to settle
            if (product === expected) begin
                $display("PASS: 0x%02h * 0x%02h = 0x%02h", in_a, in_b, product);
            end else begin
                $display("FAIL: 0x%02h * 0x%02h = 0x%02h  (expected 0x%02h)", in_a, in_b, product, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;

        // FIPS-197 Section 4.2 worked example: {57} . {13} = {fe}
        check(8'h57, 8'h13, 8'hfe);

        // FIPS-197 xtime example: xtime(0x57) = 0xae  (i.e. 0x57 * 0x02)
        check(8'h57, 8'h02, 8'hae);

        // Basic identities
        check(8'h00, 8'h05, 8'h00); // anything * 0 = 0
        check(8'h05, 8'h00, 8'h00); // 0 * anything = 0
        check(8'h5a, 8'h01, 8'h5a); // anything * 1 = itself (identity)

        if (errors == 0)
            $display("\n=== ALL GF_MULT TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
