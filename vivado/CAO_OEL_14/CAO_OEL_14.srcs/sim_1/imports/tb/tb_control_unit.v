`timescale 1ns / 1ps
// Unit testbench for the control unit.
// Every supported opcode is applied in turn and the whole group of control
// signals is compared against the table in the design. The last test applies an
// unsupported opcode, which must leave every signal at zero.
module tb_control_unit;

    reg  [3:0] opcode;
    wire       reg_write, alu_src, mem_read, mem_write, mem_to_reg, branch;
    wire [1:0] alu_op;
    integer    errors;

    control_unit uut (
        .opcode(opcode), .reg_write(reg_write), .alu_src(alu_src),
        .mem_read(mem_read), .mem_write(mem_write), .mem_to_reg(mem_to_reg),
        .branch(branch), .alu_op(alu_op)
    );

    task check;
        input [8*6-1:0] name;
        input exp_rw, exp_as, exp_mr, exp_mw, exp_m2r, exp_br;
        input [1:0] exp_op;
        begin
            #1;
            if (reg_write===exp_rw && alu_src===exp_as && mem_read===exp_mr &&
                mem_write===exp_mw && mem_to_reg===exp_m2r && branch===exp_br &&
                alu_op===exp_op)
                $display("  PASS  %0s : rw=%b as=%b mr=%b mw=%b m2r=%b br=%b alu_op=%b",
                         name, reg_write, alu_src, mem_read, mem_write,
                         mem_to_reg, branch, alu_op);
            else begin
                $display("  FAIL  %0s : rw=%b as=%b mr=%b mw=%b m2r=%b br=%b alu_op=%b",
                         name, reg_write, alu_src, mem_read, mem_write,
                         mem_to_reg, branch, alu_op);
                $display("        expected  rw=%b as=%b mr=%b mw=%b m2r=%b br=%b alu_op=%b",
                         exp_rw, exp_as, exp_mr, exp_mw, exp_m2r, exp_br, exp_op);
                errors = errors + 1;
            end
            #9;
        end
    endtask

    initial begin
        errors = 0;
        $display("\n=============== CONTROL UNIT TEST ===============");
        //                                      rw as mr mw m2r br  alu_op
        opcode=4'b0000; check("NOP  ",           0, 0, 0, 0,  0, 0, 2'b00);
        opcode=4'b0001; check("ADD  ",           1, 0, 0, 0,  0, 0, 2'b00);
        opcode=4'b0010; check("SUB  ",           1, 0, 0, 0,  0, 0, 2'b01);
        opcode=4'b0011; check("AND  ",           1, 0, 0, 0,  0, 0, 2'b10);
        opcode=4'b0100; check("OR   ",           1, 0, 0, 0,  0, 0, 2'b11);
        opcode=4'b0101; check("ADDI ",           1, 1, 0, 0,  0, 0, 2'b00);
        opcode=4'b0110; check("LOAD ",           1, 1, 1, 0,  1, 0, 2'b00);
        opcode=4'b0111; check("STORE",           0, 1, 0, 1,  0, 0, 2'b00);
        opcode=4'b1000; check("BEQ  ",           0, 0, 0, 0,  0, 1, 2'b01);
        opcode=4'b1111; check("BAD  ",           0, 0, 0, 0,  0, 0, 2'b00);

        if (errors == 0) $display("=============== CONTROL: ALL PASSED ===============\n");
        else             $display("=============== CONTROL: %0d FAILED ===============\n", errors);
        $stop;
    end

endmodule
