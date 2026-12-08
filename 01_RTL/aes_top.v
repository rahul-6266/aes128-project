// AES-128 Top-Level Module
// Iterative architecture, 4 clock cycles per round, for waveform readability.
// Integrates: sub_bytes, inv_sub_bytes, shift_rows, inv_shift_rows,
//             mix_columns, inv_mix_columns, key_expansion (on-the-fly, both directions)
// AddRoundKey is done inline as a 128-bit XOR (no separate module needed).
//
// This FSM's control sequence was validated in a cycle-accurate Python model
// against the real NIST AES-128 test vector (plaintext 00112233...ccddeeff,
// key 00010203...0c0d0e0f -> ciphertext 69c4e0d8...70b4c55a) BEFORE this
// Verilog was written, to catch any key-update/AddRoundKey timing bug in
// software first.
//
// Operation:
//   1. Assert `start` for one cycle with `mode` (0=encrypt,1=decrypt),
//      `data_in` (plaintext or ciphertext), and `key_in` (original 128-bit key) held.
//   2. Wait for `done` to go high; read `data_out`.
//   3. Pulse `rst` for one cycle before starting a new operation.
//
// Decryption first runs a 10-cycle "key pre-expansion" phase (S_KEYPRE) to
// walk the key forward from K0 to K10 (only ever holding one 128-bit key --
// the "on-the-fly" design point), before decryption rounds begin.

module aes_top (
    input  wire         clk,
    input  wire         rst,       // synchronous, active-high
    input  wire         start,     // pulse (level while in S_IDLE) to begin
    input  wire         mode,      // 0 = encrypt, 1 = decrypt
    input  wire [127:0] data_in,   // plaintext (encrypt) or ciphertext (decrypt)
    input  wire [127:0] key_in,    // original 128-bit AES key
    output reg  [127:0] data_out,
    output reg          done
);

    // ---------------- FSM state encoding ----------------
    localparam S_IDLE    = 4'd0;
    localparam S_KEYPRE  = 4'd1;  // decrypt only: forward-expand key 0 -> 10
    localparam S_INITKEY = 4'd2;  // initial AddRoundKey (K0 for enc, K10 for dec)
    localparam S_STEP1   = 4'd3;
    localparam S_STEP2   = 4'd4;
    localparam S_STEP3   = 4'd5;
    localparam S_STEP4   = 4'd6;
    localparam S_DONE    = 4'd7;

    reg [3:0]   fsm_state;
    reg [127:0] state_reg;
    reg [127:0] key_reg;
    reg [3:0]   round_counter;  // encrypt: rounds completed (0-10)
                                 // decrypt: round key currently held (10 down to 0)
    reg [3:0]   pre_counter;    // decrypt key pre-expansion counter (0-9)
    reg         mode_reg;

    // ---------------- Datapath: combinational transform blocks ----------------
    // All permanently wired to state_reg; the FSM selects which result to
    // latch each cycle. (Area could be reduced by muxing inputs instead --
    // noted as a possible optimization in the report.)
    wire [127:0] sub_out, invsub_out, shift_out, invshift_out, mix_out, invmix_out;

    sub_bytes      u_sub     (.state_in(state_reg), .state_out(sub_out));
    inv_sub_bytes  u_invsub  (.state_in(state_reg), .state_out(invsub_out));
    shift_rows     u_shift   (.state_in(state_reg), .state_out(shift_out));
    inv_shift_rows u_invshift(.state_in(state_reg), .state_out(invshift_out));
    mix_columns    u_mix     (.state_in(state_reg), .state_out(mix_out));
    inv_mix_columns u_invmix (.state_in(state_reg), .state_out(invmix_out));

    // ---------------- Key expansion: single shared instance ----------------
    // round_num/direction are muxed combinationally based on current state,
    // so key_exp_out always holds the value needed by whichever state is
    // about to use it in the sequential block below.
    reg  [3:0] key_round_num;
    reg        key_direction;
    wire [127:0] key_exp_out;

    key_expansion u_keyexp (
        .key_in    (key_reg),
        .round_num (key_round_num),
        .direction (key_direction),
        .key_out   (key_exp_out)
    );

    always @(*) begin
        key_round_num = 4'd0;
        key_direction = 1'b0;
        case (fsm_state)
            S_KEYPRE: begin
                key_round_num = pre_counter + 4'd1;
                key_direction = 1'b0;  // forward
            end
            S_STEP2: begin
                if (mode_reg) begin
                    key_round_num = round_counter;
                    key_direction = 1'b1;  // backward
                end
            end
            S_STEP3: begin
                if (!mode_reg) begin
                    key_round_num = round_counter + 4'd1;
                    key_direction = 1'b0;  // forward
                end
            end
            default: ;
        endcase
    end

    // ---------------- Main sequential FSM ----------------
    always @(posedge clk) begin
        if (rst) begin
            fsm_state     <= S_IDLE;
            done          <= 1'b0;
            data_out      <= 128'd0;
            state_reg     <= 128'd0;
            key_reg       <= 128'd0;
            round_counter <= 4'd0;
            pre_counter   <= 4'd0;
            mode_reg      <= 1'b0;
        end else begin
            case (fsm_state)

                S_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        state_reg     <= data_in;
                        key_reg       <= key_in;
                        mode_reg      <= mode;
                        round_counter <= 4'd0;
                        pre_counter   <= 4'd0;
                        fsm_state     <= mode ? S_KEYPRE : S_INITKEY;
                    end
                end

                S_KEYPRE: begin
                    key_reg <= key_exp_out;
                    if (pre_counter == 4'd9) begin
                        fsm_state <= S_INITKEY;   // this update produced K10
                    end else begin
                        pre_counter <= pre_counter + 4'd1;
                    end
                end

                S_INITKEY: begin
                    state_reg     <= state_reg ^ key_reg;
                    round_counter <= mode_reg ? 4'd10 : 4'd0;
                    fsm_state     <= S_STEP1;
                end

                S_STEP1: begin
                    state_reg <= mode_reg ? invshift_out : sub_out;
                    fsm_state <= S_STEP2;
                end

                S_STEP2: begin
                    if (!mode_reg) begin
                        state_reg <= shift_out;
                    end else begin
                        state_reg     <= invsub_out;
                        key_reg       <= key_exp_out;              // backward -> K[round_counter-1]
                        round_counter <= round_counter - 4'd1;
                    end
                    fsm_state <= S_STEP3;
                end

                S_STEP3: begin
                    if (!mode_reg) begin
                        // skip MixColumns on the final round (round_counter==9 -> processing round 10)
                        state_reg     <= (round_counter == 4'd9) ? state_reg : mix_out;
                        key_reg       <= key_exp_out;              // forward -> K[round_counter+1]
                        round_counter <= round_counter + 4'd1;
                    end else begin
                        state_reg <= state_reg ^ key_reg;          // key_reg already updated in S_STEP2
                    end
                    fsm_state <= S_STEP4;
                end

                S_STEP4: begin
                    if (!mode_reg) begin
                        state_reg <= state_reg ^ key_reg;          // key_reg already updated in S_STEP3
                        fsm_state <= (round_counter == 4'd10) ? S_DONE : S_STEP1;
                    end else begin
                        // skip InvMixColumns on the final round (round_counter==0 -> just applied K0)
                        state_reg <= (round_counter == 4'd0) ? state_reg : invmix_out;
                        fsm_state <= (round_counter == 4'd0) ? S_DONE : S_STEP1;
                    end
                end

                S_DONE: begin
                    data_out <= state_reg;
                    done     <= 1'b1;
                    // remain here; pulse rst to start a new operation
                end

                default: fsm_state <= S_IDLE;

            endcase
        end
    end

endmodule
