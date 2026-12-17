// data_mem.v
// 64 word data memory. The write is clocked and the read is combinational, so a
// value stored by one instruction can be loaded by the very next instruction.
module data_mem(
    input  wire        clk,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [15:0] addr,
    input  wire [15:0] write_data,
    output reg  [15:0] read_data
);
    reg [15:0] mem [0:63];
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1) mem[i] = 16'd0;
    end

    always @(posedge clk)
        if (mem_write)
            mem[addr[5:0]] <= write_data;

    always @(*)
        read_data = mem_read ? mem[addr[5:0]] : 16'd0;
endmodule
