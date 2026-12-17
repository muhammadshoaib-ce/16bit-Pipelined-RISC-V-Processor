// pipeline_top.v
// 16-bit five stage pipelined microprocessor: IF - ID - EX - MEM - WB
// with data forwarding, load-use stalling and branch flushing.
`timescale 1ns / 1ps

module pipeline_top(
    input wire clk,
    input wire reset
);

// =========================================================================
// Signals that are produced late but used early are declared here first.
// =========================================================================
wire        stall;
wire        branch_taken;
wire [15:0] branch_target;
wire        wb_reg_write;
wire [2:0]  wb_rd;
wire [15:0] wb_data;
wire        mem_reg_write;
wire [2:0]  mem_rd;
wire [15:0] mem_alu_result;

// =========================================================================
// Stage 1: IF, Instruction Fetch
// =========================================================================
wire [15:0] pc_out, instr_if;
wire [15:0] pc_plus1_if = pc_out + 16'd1;

pc PC (
    .clk(clk),
    .reset(reset),
    .pc_write(~stall),
    .branch_taken(branch_taken),
    .branch_target(branch_target),
    .pc_out(pc_out)
);

instr_mem IM (
    .addr(pc_out),
    .instr(instr_if)
);

// ---------------------------- IF/ID pipeline register --------------------
wire [15:0] instr_id, pc_plus1_id;

IF_ID_reg IF_ID (
    .clk(clk),
    .reset(reset),
    .write_en(~stall),
    .flush(branch_taken),
    .instr_in(instr_if),
    .pc_plus1_in(pc_plus1_if),
    .instr_out(instr_id),
    .pc_plus1_out(pc_plus1_id)
);

// =========================================================================
// Stage 2: ID, Instruction Decode and register read
// =========================================================================
wire [3:0] opcode = instr_id[15:12];
wire [2:0] rd_id  = instr_id[11:9];
wire [2:0] rs1_id = instr_id[8:6];

// R-type takes its second source from [5:3]. STORE and BEQ take it from
// [11:9]. Every other instruction has no second source, so R0 is used, which
// can never raise a hazard.
wire r_type = (opcode == 4'b0001) || (opcode == 4'b0010) ||
              (opcode == 4'b0011) || (opcode == 4'b0100);
wire rs2_hi = (opcode == 4'b0111) || (opcode == 4'b1000);

wire [2:0] rs2_id = r_type ? instr_id[5:3] :
                    rs2_hi ? instr_id[11:9] : 3'd0;

wire [15:0] imm_id = {{10{instr_id[5]}}, instr_id[5:0]};   // sign extended

wire cu_reg_write, cu_alu_src, cu_mem_read, cu_mem_write, cu_mem_to_reg, cu_branch;
wire [1:0] cu_alu_op;

control_unit CU (
    .opcode(opcode),
    .reg_write(cu_reg_write),
    .alu_src(cu_alu_src),
    .mem_read(cu_mem_read),
    .mem_write(cu_mem_write),
    .mem_to_reg(cu_mem_to_reg),
    .branch(cu_branch),
    .alu_op(cu_alu_op)
);

wire [15:0] rdata1_id, rdata2_id;

reg_file RF (
    .clk(clk),
    .we(wb_reg_write),
    .wa(wb_rd),
    .wdata(wb_data),
    .ra1(rs1_id),
    .ra2(rs2_id),
    .rdata1(rdata1_id),
    .rdata2(rdata2_id)
);

// ---------------------------- hazard detection ---------------------------
wire       ex_mem_read;
wire [2:0] id_ex_rd;

hazard_unit HU (
    .id_ex_mem_read(ex_mem_read),
    .id_ex_rd(id_ex_rd),
    .if_id_rs1(rs1_id),
    .if_id_rs2(rs2_id),
    .stall(stall)
);

// A bubble goes into the EX stage when the pipeline stalls and when a branch
// is taken. A taken branch wins, because the instruction behind it is wrong.
wire id_ex_flush = stall | branch_taken;

// ---------------------------- ID/EX pipeline register --------------------
wire        ex_reg_write, ex_alu_src, ex_mem_write, ex_mem_to_reg, ex_branch;
wire [1:0]  ex_alu_op;
wire [15:0] pc_plus1_ex, rdata1_ex, rdata2_ex, imm_ex;
wire [2:0]  rs1_ex, rs2_ex;

ID_EX_reg ID_EX (
    .clk(clk),
    .reset(reset),
    .flush(id_ex_flush),
    .reg_write_in(cu_reg_write),
    .alu_src_in(cu_alu_src),
    .mem_read_in(cu_mem_read),
    .mem_write_in(cu_mem_write),
    .mem_to_reg_in(cu_mem_to_reg),
    .branch_in(cu_branch),
    .alu_op_in(cu_alu_op),
    .pc_plus1_in(pc_plus1_id),
    .rdata1_in(rdata1_id),
    .rdata2_in(rdata2_id),
    .imm_in(imm_id),
    .rs1_in(rs1_id),
    .rs2_in(rs2_id),
    .rd_in(rd_id),

    .reg_write_out(ex_reg_write),
    .alu_src_out(ex_alu_src),
    .mem_read_out(ex_mem_read),
    .mem_write_out(ex_mem_write),
    .mem_to_reg_out(ex_mem_to_reg),
    .branch_out(ex_branch),
    .alu_op_out(ex_alu_op),
    .pc_plus1_out(pc_plus1_ex),
    .rdata1_out(rdata1_ex),
    .rdata2_out(rdata2_ex),
    .imm_out(imm_ex),
    .rs1_out(rs1_ex),
    .rs2_out(rs2_ex),
    .rd_out(id_ex_rd)
);

// =========================================================================
// Stage 3: EX, Execute
// =========================================================================
wire [1:0] forward_a, forward_b;

forwarding_unit FU (
    .id_ex_rs1(rs1_ex),
    .id_ex_rs2(rs2_ex),
    .ex_mem_reg_write(mem_reg_write),
    .ex_mem_rd(mem_rd),
    .mem_wb_reg_write(wb_reg_write),
    .mem_wb_rd(wb_rd),
    .forward_a(forward_a),
    .forward_b(forward_b)
);

// The forwarding multiplexers sit in front of the immediate multiplexer, so a
// forwarded value also reaches the data memory when the instruction is a store.
reg [15:0] fwd_a, fwd_b;

always @(*) begin
    case (forward_a)
        2'b10:   fwd_a = mem_alu_result;
        2'b01:   fwd_a = wb_data;
        default: fwd_a = rdata1_ex;
    endcase

    case (forward_b)
        2'b10:   fwd_b = mem_alu_result;
        2'b01:   fwd_b = wb_data;
        default: fwd_b = rdata2_ex;
    endcase
end

wire [15:0] alu_b = ex_alu_src ? imm_ex : fwd_b;
wire [15:0] alu_result;
wire        zero;

alu16 ALU (
    .a(fwd_a),
    .b(alu_b),
    .alu_op(ex_alu_op),
    .result(alu_result),
    .zero(zero)
);

// Branches are resolved here in the EX stage, which costs two bubbles when the
// branch is taken but keeps the decode stage simple.
assign branch_taken  = ex_branch & zero;
assign branch_target = pc_plus1_ex + imm_ex;

// ---------------------------- EX/MEM pipeline register -------------------
wire        mem_mem_read, mem_mem_write, mem_mem_to_reg;
wire [15:0] mem_store_data;

EX_MEM_reg EX_MEM (
    .clk(clk),
    .reset(reset),
    .reg_write_in(ex_reg_write),
    .mem_read_in(ex_mem_read),
    .mem_write_in(ex_mem_write),
    .mem_to_reg_in(ex_mem_to_reg),
    .alu_result_in(alu_result),
    .store_data_in(fwd_b),
    .rd_in(id_ex_rd),

    .reg_write_out(mem_reg_write),
    .mem_read_out(mem_mem_read),
    .mem_write_out(mem_mem_write),
    .mem_to_reg_out(mem_mem_to_reg),
    .alu_result_out(mem_alu_result),
    .store_data_out(mem_store_data),
    .rd_out(mem_rd)
);

// =========================================================================
// Stage 4: MEM, Memory access
// =========================================================================
wire [15:0] mem_data;

data_mem DM (
    .clk(clk),
    .mem_read(mem_mem_read),
    .mem_write(mem_mem_write),
    .addr(mem_alu_result),
    .write_data(mem_store_data),
    .read_data(mem_data)
);

// ---------------------------- MEM/WB pipeline register -------------------
wire        wb_mem_to_reg;
wire [15:0] wb_alu_result, wb_mem_data;

MEM_WB_reg MEM_WB (
    .clk(clk),
    .reset(reset),
    .reg_write_in(mem_reg_write),
    .mem_to_reg_in(mem_mem_to_reg),
    .alu_result_in(mem_alu_result),
    .mem_data_in(mem_data),
    .rd_in(mem_rd),

    .reg_write_out(wb_reg_write),
    .mem_to_reg_out(wb_mem_to_reg),
    .alu_result_out(wb_alu_result),
    .mem_data_out(wb_mem_data),
    .rd_out(wb_rd)
);

// =========================================================================
// Stage 5: WB, Write Back
// =========================================================================
assign wb_data = wb_mem_to_reg ? wb_mem_data : wb_alu_result;

endmodule
