`timescale 1ns / 1ps
// Unit testbench for the ALU. Every operation is applied with known operands
// and the result is compared against the value worked out by hand.
module tb_alu16;

    reg  [15:0] a, b;
    reg  [1:0]  alu_op;
    wire [15:0] result;
    wire        zero;
    integer     errors;

    alu16 uut (.a(a), .b(b), .alu_op(alu_op), .result(result), .zero(zero));

    task check;
        input [8*6-1:0] name;
        input [15:0] expected;
        input        exp_zero;
        begin
            #1;
            if (result === expected && zero === exp_zero)
                $display("  PASS  %0s : %0d op %0d = %0d , zero = %b",
                         name, a, b, result, zero);
            else begin
                $display("  FAIL  %0s : got %0d zero %b , expected %0d zero %b",
                         name, result, zero, expected, exp_zero);
                errors = errors + 1;
            end
            #9;
        end
    endtask

    initial begin
        errors = 0;
        $display("\n=============== ALU UNIT TEST ===============");

        a = 16'd12; b = 16'd10; alu_op = 2'b00; check("ADD ", 16'd22, 1'b0);
        a = 16'd12; b = 16'd10; alu_op = 2'b01; check("SUB ", 16'd2,  1'b0);
        a = 16'd12; b = 16'd10; alu_op = 2'b10; check("AND ", 16'd8,  1'b0);
        a = 16'd12; b = 16'd10; alu_op = 2'b11; check("OR  ", 16'd14, 1'b0);

        // the zero flag is what BEQ uses, so it is tested on its own
        a = 16'd14; b = 16'd14; alu_op = 2'b01; check("BEQ=", 16'd0,  1'b1);
        a = 16'd14; b = 16'd28; alu_op = 2'b01; check("BEQ!", 16'hFFF2, 1'b0);

        if (errors == 0) $display("=============== ALU: ALL PASSED ===============\n");
        else             $display("=============== ALU: %0d FAILED ===============\n", errors);
        $stop;
    end

endmodule
