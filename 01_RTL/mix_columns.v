// AES MixColumns transformation
// Multiplies each column of the state by the fixed matrix:
//   [02 03 01 01]
//   [01 02 03 01]
//   [01 01 02 03]
//   [03 01 01 02]
// Coefficient "1" terms are wired directly (no multiplier needed);
// coefficient 2 and 3 terms use the verified generic gf_mult module.
// state_in[127:120] = byte s0 (first byte), state_in[7:0] = byte s15 (last byte)
// Column c occupies bytes s[4c], s[4c+1], s[4c+2], s[4c+3] (top to bottom)

module mix_columns (
    input  wire [127:0] state_in,
    output wire [127:0] state_out
);

    genvar c;
    generate
        for (c = 0; c < 4; c = c + 1) begin : gen_col

            wire [7:0] a0 = state_in[127 - 8*(4*c+0) -: 8];
            wire [7:0] a1 = state_in[127 - 8*(4*c+1) -: 8];
            wire [7:0] a2 = state_in[127 - 8*(4*c+2) -: 8];
            wire [7:0] a3 = state_in[127 - 8*(4*c+3) -: 8];

            wire [7:0] a0x2, a1x2, a2x2, a3x2;
            wire [7:0] a0x3, a1x3, a2x3, a3x3;

            gf_mult m_a0x2 (.a(a0), .b(8'h02), .product(a0x2));
            gf_mult m_a1x2 (.a(a1), .b(8'h02), .product(a1x2));
            gf_mult m_a2x2 (.a(a2), .b(8'h02), .product(a2x2));
            gf_mult m_a3x2 (.a(a3), .b(8'h02), .product(a3x2));

            gf_mult m_a0x3 (.a(a0), .b(8'h03), .product(a0x3));
            gf_mult m_a1x3 (.a(a1), .b(8'h03), .product(a1x3));
            gf_mult m_a2x3 (.a(a2), .b(8'h03), .product(a2x3));
            gf_mult m_a3x3 (.a(a3), .b(8'h03), .product(a3x3));

            wire [7:0] b0 = a0x2 ^ a1x3 ^ a2    ^ a3;
            wire [7:0] b1 = a0    ^ a1x2 ^ a2x3 ^ a3;
            wire [7:0] b2 = a0    ^ a1    ^ a2x2 ^ a3x3;
            wire [7:0] b3 = a0x3 ^ a1    ^ a2    ^ a3x2;

            assign state_out[127 - 8*(4*c+0) -: 8] = b0;
            assign state_out[127 - 8*(4*c+1) -: 8] = b1;
            assign state_out[127 - 8*(4*c+2) -: 8] = b2;
            assign state_out[127 - 8*(4*c+3) -: 8] = b3;

        end
    endgenerate

endmodule
