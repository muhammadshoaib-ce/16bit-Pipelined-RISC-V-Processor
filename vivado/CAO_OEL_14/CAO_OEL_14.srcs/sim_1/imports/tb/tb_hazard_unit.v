`timescale 1ns / 1ps
// Unit testbench for the hazard detection unit.
// A stall must happen only for a true load-use hazard. Stalling when it is not
// needed is just as wrong as missing one, because every stall costs a cycle,
// so the cases that must NOT stall are tested as well.
module tb_hazard_unit;

    reg  [2:0] id_ex_rd, if_id_rs1, if_id_rs2;
    reg        id_ex_mem_read;
    wire       stall;
    integer    errors;

    hazard_unit uut (
        .id_ex_mem_read(id_ex_mem_read), .id_ex_rd(id_ex_rd),
        .if_id_rs1(if_id_rs1), .if_id_rs2(if_id_rs2),
        .stall(stall)
    );

    task check;
        input [8*24-1:0] name;
        input exp;
        begin
            #1;
            if (stall === exp)
                $display("  PASS  %0s : stall = %b", name, stall);
            else begin
                $display("  FAIL  %0s : got stall = %b , expected %b", name, stall, exp);
                errors = errors + 1;
            end
            #9;
        end
    endtask

    initial begin
        errors = 0;
        $display("\n=============== HAZARD UNIT TEST ===============");

        // 1. an ALU instruction in EX, forwarding handles it, no stall
        id_ex_mem_read=0; id_ex_rd=3'd1; if_id_rs1=3'd1; if_id_rs2=3'd2;
        check("ALU result, forward     ", 1'b0);

        // 2. a LOAD in EX and the next instruction reads that register as rs1
        id_ex_mem_read=1; id_ex_rd=3'd1; if_id_rs1=3'd1; if_id_rs2=3'd2;
        check("load-use on rs1         ", 1'b1);

        // 3. the same hazard, but the register is read as rs2
        id_ex_mem_read=1; id_ex_rd=3'd2; if_id_rs1=3'd3; if_id_rs2=3'd2;
        check("load-use on rs2         ", 1'b1);

        // 4. a LOAD in EX but the next instruction uses different registers
        id_ex_mem_read=1; id_ex_rd=3'd4; if_id_rs1=3'd1; if_id_rs2=3'd2;
        check("LOAD, no overlap        ", 1'b0);

        // 5. a LOAD whose destination is R0, which can never be read back
        id_ex_mem_read=1; id_ex_rd=3'd0; if_id_rs1=3'd0; if_id_rs2=3'd0;
        check("LOAD into R0, no stall  ", 1'b0);

        // 6. both source registers match, still exactly one stall
        id_ex_mem_read=1; id_ex_rd=3'd5; if_id_rs1=3'd5; if_id_rs2=3'd5;
        check("both sources match      ", 1'b1);

        if (errors == 0) $display("=============== HAZARD: ALL PASSED ===============\n");
        else             $display("=============== HAZARD: %0d FAILED ===============\n", errors);
        $stop;
    end

endmodule
