// AES-128 Serial-Interface Wrapper
//
// Wraps the already-verified aes_top core (UNMODIFIED -- zero risk to the
// verified encryption/decryption logic) with a narrow, board-friendly
// interface, replacing the 384-pin fully-parallel data/key/output buses
// with a 32-bit word-at-a-time interface. This brings total I/O pin count
// from 389 (over the Basys3's 106 available pins) down to 71 pins.
//
// Loading order: 4 key words (MSB word first), then 4 data words
// (plaintext for encrypt / ciphertext for decrypt, MSB word first).
// After processing, the 128-bit result is presented 4 words at a time
// on word_out, each qualified by a one-cycle word_out_valid pulse.
//
// Protocol:
//   1. Assert `start` for one cycle with `mode` held (0=encrypt,1=decrypt).
//   2. For each of the 8 words (4 key + 4 data, MSB word first):
//        drive word_in, pulse word_in_valid for one cycle.
//   3. Wait for `done`.
//   4. Read 4 words from word_out as word_out_valid pulses (MSB word first).
//   5. Pulse rst before starting a new operation.

module aes_serial_wrapper (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        mode,          // 0 = encrypt, 1 = decrypt
    input  wire [31:0] word_in,
    input  wire        word_in_valid,
    output reg  [31:0] word_out,
    output reg         word_out_valid,
    output reg         done
);

    // ---------------- Wrapper FSM ----------------
    localparam W_IDLE    = 3'd0;
    localparam W_LOAD    = 3'd1;
    localparam W_KICK    = 3'd2;  // one-cycle pulse into the core's start
    localparam W_PROCESS = 3'd3;
    localparam W_UNLOAD  = 3'd4;
    localparam W_DONE    = 3'd5;

    reg [2:0]   wrap_state;
    reg [2:0]   load_count;    // 0-7 : which of the 8 input words is next
    reg [1:0]   unload_count;  // 0-3 : which of the 4 output words is next
    reg         mode_reg;

    reg [127:0] key_shift;
    reg [127:0] data_shift;
    reg [127:0] result_reg;

    // ---------------- Verified AES core (unmodified) ----------------
    reg          core_start;
    wire [127:0] core_data_out;
    wire         core_done;

    aes_top u_core (
        .clk      (clk),
        .rst      (rst),
        .start    (core_start),
        .mode     (mode_reg),
        .data_in  (data_shift),
        .key_in   (key_shift),
        .data_out (core_data_out),
        .done     (core_done)
    );

    always @(posedge clk) begin
        if (rst) begin
            wrap_state     <= W_IDLE;
            load_count     <= 3'd0;
            unload_count   <= 2'd0;
            mode_reg       <= 1'b0;
            key_shift      <= 128'd0;
            data_shift     <= 128'd0;
            result_reg     <= 128'd0;
            core_start     <= 1'b0;
            word_out       <= 32'd0;
            word_out_valid <= 1'b0;
            done           <= 1'b0;
        end else begin
            core_start     <= 1'b0;
            word_out_valid <= 1'b0;

            case (wrap_state)

                W_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        mode_reg   <= mode;
                        load_count <= 3'd0;
                        wrap_state <= W_LOAD;
                    end
                end

                W_LOAD: begin
                    if (word_in_valid) begin
                        // words 0-3 -> key_shift, words 4-7 -> data_shift
                        // (MSB word first: word 0 occupies bits [127:96], etc.)
                        case (load_count)
                            3'd0: key_shift[127:96]  <= word_in;
                            3'd1: key_shift[95:64]   <= word_in;
                            3'd2: key_shift[63:32]   <= word_in;
                            3'd3: key_shift[31:0]    <= word_in;
                            3'd4: data_shift[127:96] <= word_in;
                            3'd5: data_shift[95:64]  <= word_in;
                            3'd6: data_shift[63:32]  <= word_in;
                            3'd7: data_shift[31:0]   <= word_in;
                        endcase

                        if (load_count == 3'd7) begin
                            wrap_state <= W_KICK;
                        end else begin
                            load_count <= load_count + 3'd1;
                        end
                    end
                end

                W_KICK: begin
                    core_start <= 1'b1;   // one-cycle pulse into aes_top
                    wrap_state <= W_PROCESS;
                end

                W_PROCESS: begin
                    if (core_done) begin
                        result_reg   <= core_data_out;
                        unload_count <= 2'd0;
                        wrap_state   <= W_UNLOAD;
                    end
                end

                W_UNLOAD: begin
                    case (unload_count)
                        2'd0: word_out <= result_reg[127:96];
                        2'd1: word_out <= result_reg[95:64];
                        2'd2: word_out <= result_reg[63:32];
                        2'd3: word_out <= result_reg[31:0];
                    endcase
                    word_out_valid <= 1'b1;

                    if (unload_count == 2'd3) begin
                        wrap_state <= W_DONE;
                    end else begin
                        unload_count <= unload_count + 2'd1;
                    end
                end

                W_DONE: begin
                    done <= 1'b1;
                    // remain here; pulse rst to start a new operation
                end

                default: wrap_state <= W_IDLE;

            endcase
        end
    end

endmodule
