# ---------------------------------------------------------------------------
# Tcl Console cheat-sheet for tb_aes_interactive (Vivado simulator, XSIM)
#
# tb_aes_interactive only generates a 100 MHz clock and instantiates aes_top;
# it applies no stimulus of its own. Set the simulation top to
# tb_aes_interactive, run "launch_simulation", and then paste the commands
# below into the Tcl Console one block at a time.
#
# set_value changes a testbench reg immediately; run advances simulation time.
# ---------------------------------------------------------------------------

# 0) Start clean (time 0, rst held high by the testbench defaults)
restart
run 20ns

# ---------------- ENCRYPTION (NIST AES-128 vector) ----------------
# 1) Release reset, select encrypt, load plaintext and key
set_value /tb_aes_interactive/rst 0
set_value /tb_aes_interactive/mode 0
set_value -radix hex /tb_aes_interactive/data_in 00112233445566778899aabbccddeeff
set_value -radix hex /tb_aes_interactive/key_in  000102030405060708090a0b0c0d0e0f
run 10ns

# 2) One-cycle start pulse
set_value /tb_aes_interactive/start 1
run 10ns
set_value /tb_aes_interactive/start 0

# 3) Let the 43-cycle encryption finish (430 ns at 100 MHz), then read the result
run 500ns
get_value /tb_aes_interactive/done
get_value -radix hex /tb_aes_interactive/data_out
# expected: 69c4e0d86a7b0430d8cdb78070b4c55a

# ---------------- DECRYPTION of the same ciphertext ----------------
# 4) A reset pulse is required between operations
set_value /tb_aes_interactive/rst 1
run 10ns
set_value /tb_aes_interactive/rst 0
set_value /tb_aes_interactive/mode 1
set_value -radix hex /tb_aes_interactive/data_in 69c4e0d86a7b0430d8cdb78070b4c55a
run 10ns
set_value /tb_aes_interactive/start 1
run 10ns
set_value /tb_aes_interactive/start 0

# 5) Decryption takes 53 cycles (530 ns)
run 600ns
get_value /tb_aes_interactive/done
get_value -radix hex /tb_aes_interactive/data_out
# expected: 00112233445566778899aabbccddeeff

# ---------------- Your own values ----------------
# Repeat steps 4-5 with any 32-hex-digit data_in / key_in and mode 0 or 1.
# Useful waveform signals:
#   add_wave /tb_aes_interactive/uut/fsm_state /tb_aes_interactive/uut/round_counter
#   add_wave -radix hex /tb_aes_interactive/uut/state_reg /tb_aes_interactive/uut/key_reg
