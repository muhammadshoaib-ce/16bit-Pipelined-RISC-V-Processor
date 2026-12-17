// alu16.v
// 16-bit combinational ALU. The zero flag is used by BEQ, which is carried out
// as a subtraction whose result is tested against zero.
module alu16(
    input  wire [15:0] a,
    input  wire [15:0] b,
    input  wire [1:0]  alu_op,
    output reg  [15:0] result,
    output wire        zero
);
    always @(*) begin
        case (alu_op)
            2'b00: result = a + b;      // ADD, ADDI, LOAD, STORE address
            2'b01: result = a - b;      // SUB, BEQ comparison
            2'b10: result = a & b;      // AND
            2'b11: result = a | b;      // OR
        endcase
    end

    assign zero = (result == 16'd0);
endmodule
