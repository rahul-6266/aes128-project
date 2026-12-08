// Testbench for sub_bytes.v and inv_sub_bytes.v
// Checks against the FIPS-197 Appendix B worked example (state after AddRoundKey round0 -> after SubBytes round1)
// Also verifies sub_bytes and inv_sub_bytes are exact inverses of each other

`timescale 1ns / 1ps

module tb_sub_bytes;

    reg  [127:0] state_in;
    wire [127:0] subbed_out;
    wire [127:0] roundtrip_out;
    integer errors;

    sub_bytes uut_fwd (
        .state_in(state_in),
        .state_out(subbed_out)
    );

    inv_sub_bytes uut_inv (
        .state_in(subbed_out),
        .state_out(roundtrip_out)
    );

    initial begin
        errors = 0;

        // FIPS-197 Appendix B worked example
        state_in = 128'h193de3bea0f4e22b9ac68d2ae9f84808;
        #10;

        if (subbed_out === 128'hd42711aee0bf98f1b8b45de51e415230) begin
            $display("PASS: SubBytes matches FIPS-197 Appendix B example");
            $display("      got = %h", subbed_out);
        end else begin
            $display("FAIL: SubBytes mismatch");
            $display("      got      = %h", subbed_out);
            $display("      expected = 128'hd42711aee0bf98f1b8b45de51e415230");
            errors = errors + 1;
        end

        // roundtrip check: inv_sub_bytes(sub_bytes(x)) must equal x
        if (roundtrip_out === state_in) begin
            $display("PASS: InvSubBytes correctly reverses SubBytes (roundtrip)");
        end else begin
            $display("FAIL: roundtrip mismatch");
            errors = errors + 1;
        end

        // additional roundtrip check with all-zero and all-FF patterns
        state_in = 128'h00000000000000000000000000000000;
        #10;
        if (roundtrip_out !== state_in) begin
            $display("FAIL: roundtrip check (all-zero) mismatch");
            errors = errors + 1;
        end else begin
            $display("PASS: roundtrip check (all-zero pattern)");
        end

        state_in = 128'hffffffffffffffffffffffffffffffff;
        #10;
        if (roundtrip_out !== state_in) begin
            $display("FAIL: roundtrip check (all-FF) mismatch");
            errors = errors + 1;
        end else begin
            $display("PASS: roundtrip check (all-FF pattern)");
        end

        if (errors == 0)
            $display("\n=== ALL SUB_BYTES TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
