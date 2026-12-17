// reg_file.v
// Eight registers, 16 bits wide. Two asynchronous read ports used by the ID
// stage and one synchronous write port driven by the WB stage.
// R0 is hardwired to zero: it is never written and always reads as zero.
// The read ports contain an internal bypass, which models a register file that
// writes in the first half of the cycle and reads in the second half. This is
// what removes the need for a forwarding path from WB back into the ID stage.
module reg_file(
    input  wire        clk,
    input  wire        we,
    input  wire [2:0]  wa,
    input  wire [15:0] wdata,
    input  wire [2:0]  ra1,
    input  wire [2:0]  ra2,
    output wire [15:0] rdata1,
    output wire [15:0] rdata2
);
    reg [15:0] regs [0:7];
    integer i;

    initial begin
        for (i = 0; i < 8; i = i + 1) regs[i] = 16'd0;
    end

    always @(posedge clk)
        if (we && wa != 3'd0)
            regs[wa] <= wdata;

    assign rdata1 = (ra1 == 3'd0)            ? 16'd0 :
                    (we && (wa == ra1))      ? wdata :
                                               regs[ra1];

    assign rdata2 = (ra2 == 3'd0)            ? 16'd0 :
                    (we && (wa == ra2))      ? wdata :
                                               regs[ra2];
endmodule
