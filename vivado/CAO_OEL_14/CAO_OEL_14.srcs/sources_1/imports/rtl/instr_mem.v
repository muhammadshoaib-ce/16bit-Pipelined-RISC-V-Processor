// instr_mem.v
// 64 word instruction ROM. Every location not used by the test program holds
// 16'h0000, which decodes as NOP.
//
// Instruction formats (16 bits):
//   R-type : [15:12] opcode | [11:9] rd  | [8:6] rs1 | [5:3] rs2 | [2:0] unused
//   I-type : [15:12] opcode | [11:9] rd  | [8:6] rs1 | [5:0] immediate (signed)
//   STORE  : [15:12] opcode | [11:9] rs2 | [8:6] rs1 | [5:0] offset
//   BEQ    : [15:12] opcode | [11:9] rs2 | [8:6] rs1 | [5:0] offset
module instr_mem(
    input  wire [15:0] addr,
    output wire [15:0] instr
);
    reg [15:0] mem [0:63];
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1)
            mem[i] = 16'h0000;                 // NOP everywhere

        mem[0]  = 16'h520C;   // ADDI  R1, R0, 12     R1 = 12
        mem[1]  = 16'h540A;   // ADDI  R2, R0, 10     R2 = 10
        mem[2]  = 16'h1650;   // ADD   R3, R1, R2     R3 = 22
        mem[3]  = 16'h2850;   // SUB   R4, R1, R2     R4 = 2
        mem[4]  = 16'h3A50;   // AND   R5, R1, R2     R5 = 8
        mem[5]  = 16'h4C50;   // OR    R6, R1, R2     R6 = 14
        mem[6]  = 16'h1EE0;   // ADD   R7, R3, R4     R7 = 24
        mem[7]  = 16'h2FD0;   // SUB   R7, R7, R2     R7 = 14
        mem[8]  = 16'h7E00;   // STORE R7, 0(R0)      mem[0] = 14
        mem[9]  = 16'h6200;   // LOAD  R1, 0(R0)      R1 = 14
        mem[10] = 16'h1448;   // ADD   R2, R1, R1     R2 = 28   load-use hazard
        mem[11] = 16'h8442;   // BEQ   R1, R2, 2      not taken (14 != 28)
        mem[12] = 16'h5C07;   // ADDI  R6, R0, 7      R6 = 7
        mem[13] = 16'h8242;   // BEQ   R1, R1, 2      taken, target = 16
        mem[14] = 16'h561F;   // ADDI  R3, R0, 31     must be flushed
        mem[15] = 16'h581F;   // ADDI  R4, R0, 31     must be flushed
        mem[16] = 16'h5A01;   // ADDI  R5, R0, 1      R5 = 1
    end

    assign instr = mem[addr[5:0]];
endmodule
