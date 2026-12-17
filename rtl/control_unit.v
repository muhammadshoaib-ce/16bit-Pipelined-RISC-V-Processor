// control_unit.v
// Combinational decoder. Every control signal is cleared before the case
// statement, so an opcode that matches nothing produces a NOP and no latch is
// inferred. The control signals produced here travel down the pipeline inside
// the pipeline registers, so each one arrives at the stage that needs it.
module control_unit(
    input  wire [3:0] opcode,
    output reg        reg_write,
    output reg        alu_src,
    output reg        mem_read,
    output reg        mem_write,
    output reg        mem_to_reg,
    output reg        branch,
    output reg  [1:0] alu_op
);
    always @(*) begin
        reg_write  = 1'b0;
        alu_src    = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        mem_to_reg = 1'b0;
        branch     = 1'b0;
        alu_op     = 2'b00;

        case (opcode)
            4'b0001: begin reg_write = 1; alu_op = 2'b00; end                 // ADD
            4'b0010: begin reg_write = 1; alu_op = 2'b01; end                 // SUB
            4'b0011: begin reg_write = 1; alu_op = 2'b10; end                 // AND
            4'b0100: begin reg_write = 1; alu_op = 2'b11; end                 // OR
            4'b0101: begin reg_write = 1; alu_src = 1; alu_op = 2'b00; end    // ADDI
            4'b0110: begin reg_write = 1; alu_src = 1; mem_read = 1;
                           mem_to_reg = 1; alu_op = 2'b00; end                // LOAD
            4'b0111: begin alu_src = 1; mem_write = 1; alu_op = 2'b00; end    // STORE
            4'b1000: begin branch = 1; alu_op = 2'b01; end                    // BEQ
            default: ;                                                        // NOP
        endcase
    end
endmodule
