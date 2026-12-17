// pc.v
// Program Counter for the 16-bit pipelined microprocessor.
// The memory is word addressed, so the PC counts 0, 1, 2, 3 and not 0, 4, 8.
// pc_write is driven low by the hazard unit to freeze the pipeline for one cycle.
module pc(
    input  wire        clk,
    input  wire        reset,
    input  wire        pc_write,        // 0 = hold the current address (stall)
    input  wire        branch_taken,
    input  wire [15:0] branch_target,
    output reg  [15:0] pc_out
);
    always @(posedge clk) begin
        if (reset)
            pc_out <= 16'd0;
        else if (branch_taken)
            pc_out <= branch_target;
        else if (pc_write)
            pc_out <= pc_out + 16'd1;
    end
endmodule
