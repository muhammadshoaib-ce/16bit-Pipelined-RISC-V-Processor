`timescale 1ns / 1ps
// Unit testbench for the forwarding unit.
// The top level test program cannot reach every case on its own, in particular
// the priority case where EX/MEM and MEM/WB both hold the same destination
// register, and the two cases where forwarding must be blocked. They are
// applied directly here.
//   forward = 00 register file , 10 from EX/MEM , 01 from MEM/WB
module tb_forwarding_unit;

    reg  [2:0] id_ex_rs1, id_ex_rs2;
    reg        ex_mem_reg_write, mem_wb_reg_write;
    reg  [2:0] ex_mem_rd, mem_wb_rd;
    wire [1:0] forward_a, forward_b;
    integer    errors;

    forwarding_unit uut (
        .id_ex_rs1(id_ex_rs1), .id_ex_rs2(id_ex_rs2),
        .ex_mem_reg_write(ex_mem_reg_write), .ex_mem_rd(ex_mem_rd),
        .mem_wb_reg_write(mem_wb_reg_write), .mem_wb_rd(mem_wb_rd),
        .forward_a(forward_a), .forward_b(forward_b)
    );

    task check;
        input [8*22-1:0] name;
        input [1:0] exp_a, exp_b;
        begin
            #1;
            if (forward_a === exp_a && forward_b === exp_b)
                $display("  PASS  %0s : fwdA=%b fwdB=%b", name, forward_a, forward_b);
            else begin
                $display("  FAIL  %0s : got fwdA=%b fwdB=%b , expected %b and %b",
                         name, forward_a, forward_b, exp_a, exp_b);
                errors = errors + 1;
            end
            #9;
        end
    endtask

    initial begin
        errors = 0;
        $display("\n=============== FORWARDING UNIT TEST ===============");

        // 1. nothing in the pipeline matches, both operands come from the file
        id_ex_rs1=3'd1; id_ex_rs2=3'd2;
        ex_mem_reg_write=0; ex_mem_rd=3'd0;
        mem_wb_reg_write=0; mem_wb_rd=3'd0;
        check("no hazard          ", 2'b00, 2'b00);

        // 2. the instruction one slot ahead writes R1
        ex_mem_reg_write=1; ex_mem_rd=3'd1;
        check("EX/MEM to operand A", 2'b10, 2'b00);

        // 3. the instruction two slots ahead writes R2
        ex_mem_reg_write=0; ex_mem_rd=3'd0;
        mem_wb_reg_write=1; mem_wb_rd=3'd2;
        check("MEM/WB to operand B", 2'b00, 2'b01);

        // 4. both operands forwarded at once, from different stages
        ex_mem_reg_write=1; ex_mem_rd=3'd2;
        mem_wb_reg_write=1; mem_wb_rd=3'd1;
        check("both operands      ", 2'b01, 2'b10);

        // 5. PRIORITY: both stages hold R1, the newer one must win
        ex_mem_reg_write=1; ex_mem_rd=3'd1;
        mem_wb_reg_write=1; mem_wb_rd=3'd1;
        check("priority EX over WB", 2'b10, 2'b00);

        // 6. destination is R0, which is always zero and must never forward
        ex_mem_reg_write=1; ex_mem_rd=3'd0;
        mem_wb_reg_write=1; mem_wb_rd=3'd0;
        id_ex_rs1=3'd0;     id_ex_rs2=3'd0;
        check("R0 never forwards  ", 2'b00, 2'b00);

        // 7. a STORE or BEQ ahead writes no register, so no forwarding
        id_ex_rs1=3'd1; id_ex_rs2=3'd2;
        ex_mem_reg_write=0; ex_mem_rd=3'd1;
        mem_wb_reg_write=0; mem_wb_rd=3'd2;
        check("reg_write low      ", 2'b00, 2'b00);

        if (errors == 0) $display("=============== FORWARDING: ALL PASSED ===============\n");
        else             $display("=============== FORWARDING: %0d FAILED ===============\n", errors);
        $stop;
    end

endmodule
