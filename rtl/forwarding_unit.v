// forwarding_unit.v
// Resolves RAW hazards without stalling by sending a result that has been
// computed but not yet written back straight to the input of the ALU.
//   00 = take the value read from the register file
//   10 = take the ALU result held in EX/MEM   (distance of one instruction)
//   01 = take the write back value from MEM/WB (distance of two instructions)
// EX/MEM is tested first because it holds the newer of the two results.
// A destination of R0 never forwards, since R0 is permanently zero.
module forwarding_unit(
    input  wire [2:0] id_ex_rs1,
    input  wire [2:0] id_ex_rs2,
    input  wire       ex_mem_reg_write,
    input  wire [2:0] ex_mem_rd,
    input  wire       mem_wb_reg_write,
    input  wire [2:0] mem_wb_rd,
    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b
);
    always @(*) begin
        // first operand
        if (ex_mem_reg_write && (ex_mem_rd != 3'd0) && (ex_mem_rd == id_ex_rs1))
            forward_a = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 3'd0) && (mem_wb_rd == id_ex_rs1))
            forward_a = 2'b01;
        else
            forward_a = 2'b00;

        // second operand
        if (ex_mem_reg_write && (ex_mem_rd != 3'd0) && (ex_mem_rd == id_ex_rs2))
            forward_b = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 3'd0) && (mem_wb_rd == id_ex_rs2))
            forward_b = 2'b01;
        else
            forward_b = 2'b00;
    end
endmodule
