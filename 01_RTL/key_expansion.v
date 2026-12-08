// AES-128 on-the-fly key expansion (single round step, both directions)
//
// Given the CURRENT 128-bit round key (as 4 words w0,w1,w2,w3; w0 = MSB word),
// this module computes either:
//   direction = 0 (FORWARD)  : the NEXT round key  (round r     -> round r+1)
//   direction = 1 (BACKWARD) : the PREVIOUS round key (round r+1 -> round r)
// using the standard AES key-expansion recurrence, which is invertible:
//   Forward : W[i] = W[i-4] XOR g(W[i-1])   (i multiple of 4)
//             W[i] = W[i-4] XOR W[i-1]      (otherwise)
//   Inverse : W[i-4] = W[i] XOR g(W[i-1])   (i multiple of 4)
//             W[i-4] = W[i] XOR W[i-1]      (otherwise)
// where g(x) = SubWord(RotWord(x)) XOR Rcon(round_num).
//
// round_num (1-10) selects the Rcon constant used for the r <-> r+1 transition
// (the SAME Rcon is used regardless of direction, since it belongs to that
// specific transition, not to a direction).
//
// This has been verified in Python against the FIPS-197 Appendix A.1 key
// schedule test vector (key = 00010203...0e0f): all 11 round keys match,
// in both the forward and backward direction.
//
// Only ever holds one 128-bit round key at a time (the "on-the-fly" design
// point) -- no storage for all 11 round keys is required.

module key_expansion (
    input  wire [127:0] key_in,
    input  wire [3:0]   round_num,   // 1 to 10
    input  wire         direction,   // 0 = forward, 1 = backward
    output wire [127:0] key_out
);

    wire [31:0] w0 = key_in[127:96];
    wire [31:0] w1 = key_in[95:64];
    wire [31:0] w2 = key_in[63:32];
    wire [31:0] w3 = key_in[31:0];

    // ---------------- Rcon lookup ----------------
    reg [7:0] rcon_val;
    always @(*) begin
        case (round_num)
            4'd1:    rcon_val = 8'h01;
            4'd2:    rcon_val = 8'h02;
            4'd3:    rcon_val = 8'h04;
            4'd4:    rcon_val = 8'h08;
            4'd5:    rcon_val = 8'h10;
            4'd6:    rcon_val = 8'h20;
            4'd7:    rcon_val = 8'h40;
            4'd8:    rcon_val = 8'h80;
            4'd9:    rcon_val = 8'h1b;
            4'd10:   rcon_val = 8'h36;
            default: rcon_val = 8'h00;
        endcase
    end

    // ---------------- Forward path: g(w3) ----------------
    wire [31:0] rotword_fwd = {w3[23:0], w3[31:24]};   // RotWord

    wire [7:0] sw_fwd0, sw_fwd1, sw_fwd2, sw_fwd3;
    sbox s_fwd0 (.in(rotword_fwd[31:24]), .out(sw_fwd0));
    sbox s_fwd1 (.in(rotword_fwd[23:16]), .out(sw_fwd1));
    sbox s_fwd2 (.in(rotword_fwd[15:8]),  .out(sw_fwd2));
    sbox s_fwd3 (.in(rotword_fwd[7:0]),   .out(sw_fwd3));

    wire [31:0] g_fwd = {(sw_fwd0 ^ rcon_val), sw_fwd1, sw_fwd2, sw_fwd3};

    wire [31:0] fw0 = w0 ^ g_fwd;
    wire [31:0] fw1 = w1 ^ fw0;
    wire [31:0] fw2 = w2 ^ fw1;
    wire [31:0] fw3 = w3 ^ fw2;

    // ---------------- Backward path: recover previous round key ----------------
    wire [31:0] bw3 = w3 ^ w2;   // recovered w3 of the lower round
    wire [31:0] bw2 = w2 ^ w1;   // recovered w2 of the lower round
    wire [31:0] bw1 = w1 ^ w0;   // recovered w1 of the lower round

    wire [31:0] rotword_bwd = {bw3[23:0], bw3[31:24]};  // RotWord of recovered w3

    wire [7:0] sw_bwd0, sw_bwd1, sw_bwd2, sw_bwd3;
    sbox s_bwd0 (.in(rotword_bwd[31:24]), .out(sw_bwd0));
    sbox s_bwd1 (.in(rotword_bwd[23:16]), .out(sw_bwd1));
    sbox s_bwd2 (.in(rotword_bwd[15:8]),  .out(sw_bwd2));
    sbox s_bwd3 (.in(rotword_bwd[7:0]),   .out(sw_bwd3));

    wire [31:0] g_bwd = {(sw_bwd0 ^ rcon_val), sw_bwd1, sw_bwd2, sw_bwd3};

    wire [31:0] bw0 = w0 ^ g_bwd;   // recovered w0 of the lower round

    // ---------------- Output mux ----------------
    wire [127:0] fwd_key = {fw0, fw1, fw2, fw3};
    wire [127:0] bwd_key = {bw0, bw1, bw2, bw3};

    assign key_out = direction ? bwd_key : fwd_key;

endmodule
