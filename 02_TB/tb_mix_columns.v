// Testbench for mix_columns.v and inv_mix_columns.v
// Checks against the FIPS-197 Appendix B worked example (state after ShiftRows -> after MixColumns, round 1)
// Also verifies mix_columns and inv_mix_columns are exact inverses of each other

`timescale 1ns / 1ps

module tb_mix_columns;

    reg  [127:0] state_in;
    wire [127:0] mixed_out;
    wire [127:0] roundtrip_out;
    integer errors;

    mix_columns uut_fwd (
        .state_in(state_in),
        .state_out(mixed_out)
    );

    inv_mix_columns uut_inv (
        .state_in(mixed_out),
        .state_out(roundtrip_out)
    );

    initial begin
        errors = 0;

        // FIPS-197 Appendix B worked example (round 1: after ShiftRows -> after MixColumns)
        state_in = 128'hd4bf5d30e0b452aeb84111f11e2798e5;
        #10;

        if (mixed_out === 128'h046681e5e0cb199a48f8d37a2806264c) begin
            $display("PASS: MixColumns matches FIPS-197 Appendix B example");
            $display("      got = %h", mixed_out);
        end else begin
            $display("FAIL: MixColumns mismatch");
            $display("      got      = %h", mixed_out);
            $display("      expected = 128'h046681e5e0cb199a48f8d37a2806264c");
            errors = errors + 1;
        end

        // roundtrip check: inv_mix_columns(mix_columns(x)) must equal x
        if (roundtrip_out === state_in) begin
            $display("PASS: InvMixColumns correctly reverses MixColumns (roundtrip)");
        end else begin
            $display("FAIL: roundtrip mismatch");
            $display("      got      = %h", roundtrip_out);
            $display("      expected = %h", state_in);
            errors = errors + 1;
        end

        // additional roundtrip checks with different patterns
        state_in = 128'h000102030405060708090a0b0c0d0e0f;
        #10;
        if (roundtrip_out !== state_in) begin
            $display("FAIL: roundtrip check #2 mismatch");
            errors = errors + 1;
        end else begin
            $display("PASS: roundtrip check #2 (sequential byte pattern)");
        end

        state_in = 128'hffffffffffffffffffffffffffffffff;
        #10;
        if (roundtrip_out !== state_in) begin
            $display("FAIL: roundtrip check #3 (all-FF) mismatch");
            errors = errors + 1;
        end else begin
            $display("PASS: roundtrip check #3 (all-FF pattern)");
        end

        if (errors == 0)
            $display("\n=== ALL MIX_COLUMNS TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
