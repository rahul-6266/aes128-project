// AES InvMixColumns transformation
// Multiplies each column of the state by the fixed inverse matrix:
//   [0e 0b 0d 09]
//   [09 0e 0b 0d]
//   [0d 09 0e 0b]
//   [0b 0d 09 0e]
// All coefficients are non-trivial here, so every term uses the
// verified generic gf_mult module (16 instances per column).
// state_in[127:120] = byte s0 (first byte), state_in[7:0] = byte s15 (last byte)
// Column c occupies bytes s[4c], s[4c+1], s[4c+2], s[4c+3] (top to bottom)

module inv_mix_columns (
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

            // products needed: each byte x each of {0x0e, 0x0b, 0x0d, 0x09}
            wire [7:0] a0x0e, a0x0b, a0x0d, a0x09;
            wire [7:0] a1x0e, a1x0b, a1x0d, a1x09;
            wire [7:0] a2x0e, a2x0b, a2x0d, a2x09;
            wire [7:0] a3x0e, a3x0b, a3x0d, a3x09;

            gf_mult m_a0x0e (.a(a0), .b(8'h0e), .product(a0x0e));
            gf_mult m_a0x0b (.a(a0), .b(8'h0b), .product(a0x0b));
            gf_mult m_a0x0d (.a(a0), .b(8'h0d), .product(a0x0d));
            gf_mult m_a0x09 (.a(a0), .b(8'h09), .product(a0x09));

            gf_mult m_a1x0e (.a(a1), .b(8'h0e), .product(a1x0e));
            gf_mult m_a1x0b (.a(a1), .b(8'h0b), .product(a1x0b));
            gf_mult m_a1x0d (.a(a1), .b(8'h0d), .product(a1x0d));
            gf_mult m_a1x09 (.a(a1), .b(8'h09), .product(a1x09));

            gf_mult m_a2x0e (.a(a2), .b(8'h0e), .product(a2x0e));
            gf_mult m_a2x0b (.a(a2), .b(8'h0b), .product(a2x0b));
            gf_mult m_a2x0d (.a(a2), .b(8'h0d), .product(a2x0d));
            gf_mult m_a2x09 (.a(a2), .b(8'h09), .product(a2x09));

            gf_mult m_a3x0e (.a(a3), .b(8'h0e), .product(a3x0e));
            gf_mult m_a3x0b (.a(a3), .b(8'h0b), .product(a3x0b));
            gf_mult m_a3x0d (.a(a3), .b(8'h0d), .product(a3x0d));
            gf_mult m_a3x09 (.a(a3), .b(8'h09), .product(a3x09));

            wire [7:0] b0 = a0x0e ^ a1x0b ^ a2x0d ^ a3x09;
            wire [7:0] b1 = a0x09 ^ a1x0e ^ a2x0b ^ a3x0d;
            wire [7:0] b2 = a0x0d ^ a1x09 ^ a2x0e ^ a3x0b;
            wire [7:0] b3 = a0x0b ^ a1x0d ^ a2x09 ^ a3x0e;

            assign state_out[127 - 8*(4*c+0) -: 8] = b0;
            assign state_out[127 - 8*(4*c+1) -: 8] = b1;
            assign state_out[127 - 8*(4*c+2) -: 8] = b2;
            assign state_out[127 - 8*(4*c+3) -: 8] = b3;

        end
    endgenerate

endmodule
