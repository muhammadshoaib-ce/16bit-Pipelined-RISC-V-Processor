`timescale 1ns / 1ps
// Top level testbench for the 16-bit pipelined microprocessor.
// It drives the clock and reset, prints the state of the pipeline once every
// cycle on the console, and checks the final architectural state by itself.
module tb_pipeline;

    reg clk;
    reg reset;
    integer cycle;
    integer errors;

    pipeline_top DUT (
        .clk(clk),
        .reset(reset)
    );

    // 10 ns clock period, so one pipeline stage takes 10 ns
    always #5 clk = ~clk;

    initial begin
        clk   = 0;
        reset = 1;
        cycle = 0;
        errors = 0;
        #12 reset = 0;      // release reset after the first edge
    end

    // ---------------- per cycle console report ----------------
    always @(negedge clk) begin
        if (!reset) begin
            cycle = cycle + 1;
            $display("cycle %0d  t=%0t  PC=%0d  IF=%h  ID=%h  stall=%b  flush=%b  fwdA=%b  fwdB=%b  alu=%0d",
                     cycle, $time, DUT.pc_out, DUT.instr_if, DUT.instr_id,
                     DUT.stall, DUT.branch_taken,
                     DUT.forward_a, DUT.forward_b, DUT.alu_result);
        end
    end

    // ---------------- self check at the end of the run ----------------
    task check;
        input [8*10-1:0] name;
        input [15:0] got;
        input [15:0] expected;
        begin
            if (got === expected)
                $display("  PASS  %0s = %0d", name, got);
            else begin
                $display("  FAIL  %0s = %0d , expected %0d", name, got, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        #300;
        $display("\n=============== FINAL ARCHITECTURAL STATE ===============");
        check("R1", DUT.RF.regs[1], 16'd14);
        check("R2", DUT.RF.regs[2], 16'd28);
        check("R3", DUT.RF.regs[3], 16'd22);   // 31 would mean the flush failed
        check("R4", DUT.RF.regs[4], 16'd2);    // 31 would mean the flush failed
        check("R5", DUT.RF.regs[5], 16'd1);
        check("R6", DUT.RF.regs[6], 16'd7);
        check("R7", DUT.RF.regs[7], 16'd14);
        check("dmem[0]", DUT.DM.mem[0], 16'd14);

        if (errors == 0)
            $display("=============== ALL CHECKS PASSED ===============\n");
        else
            $display("=============== %0d CHECK(S) FAILED ===============\n", errors);

        $stop;              // stop here so the waveform stays on screen
    end

endmodule
