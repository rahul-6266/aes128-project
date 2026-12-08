// Generic GF(2^8) multiplier for AES
// Computes a * b in GF(2^8) with AES reduction polynomial x^8+x^4+x^3+x+1 (0x11B)
// Uses the standard "Russian peasant multiplication" (shift-and-add-with-reduction) algorithm
// Fully combinational, synthesizable (fixed 8-iteration loop unrolls at synthesis)
// Reusable: instantiate with any constant on port b (0x02, 0x03, 0x09, 0x0b, 0x0d, 0x0e, ...)

module gf_mult (
    input  wire [7:0] a,
    input  wire [7:0] b,
    output wire [7:0] product
);

    function [7:0] gf_mult_func;
        input [7:0] in_a;
        input [7:0] in_b;
        reg   [7:0] p;
        reg   [7:0] aa;
        reg   [7:0] bb;
        integer i;
        begin
            p  = 8'h00;
            aa = in_a;
            bb = in_b;
            for (i = 0; i < 8; i = i + 1) begin
                if (bb[0] == 1'b1)
                    p = p ^ aa;

                if (aa[7] == 1'b1)
                    aa = (aa << 1) ^ 8'h1B;  // reduce mod x^8+x^4+x^3+x+1
                else
                    aa = aa << 1;

                bb = bb >> 1;
            end
            gf_mult_func = p;
        end
    endfunction

    assign product = gf_mult_func(a, b);

endmodule
