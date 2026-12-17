// pipeline_regs.v
// The four pipeline registers that separate the five stages.
// Every one of them clears to zero on reset. IF/ID and ID/EX also carry a flush
// input, which is what creates a bubble after a taken branch or during a stall.

// ---------------------------------------------------------------- IF / ID ---
module IF_ID_reg(
    input  wire        clk,
    input  wire        reset,
    input  wire        write_en,          // 0 = hold the current instruction
    input  wire        flush,             // 1 = replace it with a NOP
    input  wire [15:0] instr_in,
    input  wire [15:0] pc_plus1_in,
    output reg  [15:0] instr_out,
    output reg  [15:0] pc_plus1_out
);
    always @(posedge clk) begin
        if (reset || flush) begin
            instr_out    <= 16'h0000;
            pc_plus1_out <= 16'd0;
        end
        else if (write_en) begin
            instr_out    <= instr_in;
            pc_plus1_out <= pc_plus1_in;
        end
    end
endmodule

// ---------------------------------------------------------------- ID / EX ---
module ID_EX_reg(
    input  wire        clk,
    input  wire        reset,
    input  wire        flush,
    input  wire        reg_write_in, alu_src_in, mem_read_in,
    input  wire        mem_write_in, mem_to_reg_in, branch_in,
    input  wire [1:0]  alu_op_in,
    input  wire [15:0] pc_plus1_in, rdata1_in, rdata2_in, imm_in,
    input  wire [2:0]  rs1_in, rs2_in, rd_in,
    output reg         reg_write_out, alu_src_out, mem_read_out,
    output reg         mem_write_out, mem_to_reg_out, branch_out,
    output reg  [1:0]  alu_op_out,
    output reg  [15:0] pc_plus1_out, rdata1_out, rdata2_out, imm_out,
    output reg  [2:0]  rs1_out, rs2_out, rd_out
);
    always @(posedge clk) begin
        if (reset || flush) begin
            reg_write_out  <= 1'b0;   alu_src_out    <= 1'b0;
            mem_read_out   <= 1'b0;   mem_write_out  <= 1'b0;
            mem_to_reg_out <= 1'b0;   branch_out     <= 1'b0;
            alu_op_out     <= 2'b00;
            pc_plus1_out   <= 16'd0;  rdata1_out     <= 16'd0;
            rdata2_out     <= 16'd0;  imm_out        <= 16'd0;
            rs1_out        <= 3'd0;   rs2_out        <= 3'd0;
            rd_out         <= 3'd0;
        end
        else begin
            reg_write_out  <= reg_write_in;   alu_src_out    <= alu_src_in;
            mem_read_out   <= mem_read_in;    mem_write_out  <= mem_write_in;
            mem_to_reg_out <= mem_to_reg_in;  branch_out     <= branch_in;
            alu_op_out     <= alu_op_in;
            pc_plus1_out   <= pc_plus1_in;    rdata1_out     <= rdata1_in;
            rdata2_out     <= rdata2_in;      imm_out        <= imm_in;
            rs1_out        <= rs1_in;         rs2_out        <= rs2_in;
            rd_out         <= rd_in;
        end
    end
endmodule

// --------------------------------------------------------------- EX / MEM ---
module EX_MEM_reg(
    input  wire        clk,
    input  wire        reset,
    input  wire        reg_write_in, mem_read_in, mem_write_in, mem_to_reg_in,
    input  wire [15:0] alu_result_in, store_data_in,
    input  wire [2:0]  rd_in,
    output reg         reg_write_out, mem_read_out, mem_write_out, mem_to_reg_out,
    output reg  [15:0] alu_result_out, store_data_out,
    output reg  [2:0]  rd_out
);
    always @(posedge clk) begin
        if (reset) begin
            reg_write_out  <= 1'b0;   mem_read_out   <= 1'b0;
            mem_write_out  <= 1'b0;   mem_to_reg_out <= 1'b0;
            alu_result_out <= 16'd0;  store_data_out <= 16'd0;
            rd_out         <= 3'd0;
        end
        else begin
            reg_write_out  <= reg_write_in;   mem_read_out   <= mem_read_in;
            mem_write_out  <= mem_write_in;   mem_to_reg_out <= mem_to_reg_in;
            alu_result_out <= alu_result_in;  store_data_out <= store_data_in;
            rd_out         <= rd_in;
        end
    end
endmodule

// --------------------------------------------------------------- MEM / WB ---
module MEM_WB_reg(
    input  wire        clk,
    input  wire        reset,
    input  wire        reg_write_in, mem_to_reg_in,
    input  wire [15:0] alu_result_in, mem_data_in,
    input  wire [2:0]  rd_in,
    output reg         reg_write_out, mem_to_reg_out,
    output reg  [15:0] alu_result_out, mem_data_out,
    output reg  [2:0]  rd_out
);
    always @(posedge clk) begin
        if (reset) begin
            reg_write_out  <= 1'b0;   mem_to_reg_out <= 1'b0;
            alu_result_out <= 16'd0;  mem_data_out   <= 16'd0;
            rd_out         <= 3'd0;
        end
        else begin
            reg_write_out  <= reg_write_in;   mem_to_reg_out <= mem_to_reg_in;
            alu_result_out <= alu_result_in;  mem_data_out   <= mem_data_in;
            rd_out         <= rd_in;
        end
    end
endmodule
