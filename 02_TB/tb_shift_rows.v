// Testbench for shift_rows.v and inv_shift_rows.v
// Checks against the FIPS-197 Appendix B worked example (state after SubBytes -> after ShiftRows)
// Also verifies shift_rows and inv_shift_rows are exact inverses of each other

`timescale 1ns / 1ps

module tb_shift_rows;

    reg  [127:0] state_in;
    wire [127:0] shifted_out;
    wire [127:0] roundtrip_out;
    integer errors;

    shift_rows uut_fwd (
        .state_in(state_in),
        .state_out(shifted_out)
    );

    inv_shift_rows uut_inv (
        .state_in(shifted_out),
        .state_out(roundtrip_out)
    );

    initial begin
        errors = 0;

        // FIPS-197 Appendix B worked example
        state_in = 128'hd42711aee0bf98f1b8b45de51e415230;
        #10;

        if (shifted_out === 128'hd4bf5d30e0b452aeb84111f11e2798e5) begin
            $display("PASS: ShiftRows matches FIPS-197 Appendix B example");
            $display("      got      = %h", shifted_out);
        end else begin
            $display("FAIL: ShiftRows mismatch");
            $display("      got      = %h", shifted_out);
            $display("      expected = 128'hd4bf5d30e0b452aeb84111f11e2798e5");
            errors = errors + 1;
        end

        // roundtrip check: inv_shift_rows(shift_rows(x)) must equal x
        if (roundtrip_out === state_in) begin
            $display("PASS: InvShiftRows correctly reverses ShiftRows (roundtrip)");
        end else begin
            $display("FAIL: roundtrip mismatch");
            $display("      got      = %h", roundtrip_out);
            $display("      expected = %h", state_in);
            errors = errors + 1;
        end

        // additional roundtrip check with a different pattern
        state_in = 128'h000102030405060708090a0b0c0d0e0f;
        #10;
        if (roundtrip_out === state_in) begin
            $display("PASS: roundtrip check #2 (sequential byte pattern)");
        end else begin
            $display("FAIL: roundtrip check #2 mismatch");
            errors = errors + 1;
        end

        if (errors == 0)
            $display("\n=== ALL SHIFT_ROWS TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", errors);

        $finish;
    end

endmodule
