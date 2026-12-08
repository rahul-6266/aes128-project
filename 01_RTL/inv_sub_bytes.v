// AES InvSubBytes transformation
// Applies the inverse S-box (inv_sbox.v) independently to each of the 16 bytes of the state
// state_in[127:120] = byte s0 (first byte), state_in[7:0] = byte s15 (last byte)

module inv_sub_bytes (
    input  wire [127:0] state_in,
    output wire [127:0] state_out
);

    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : gen_inv_sub_bytes
            inv_sbox u_inv_sbox (
                .in  (state_in[127 - 8*i -: 8]),
                .out (state_out[127 - 8*i -: 8])
            );
        end
    endgenerate

endmodule
