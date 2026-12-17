// hazard_unit.v
// Detects the one hazard that forwarding cannot fix, the load-use hazard.
// A LOAD produces its value only at the end of the MEM stage, so an instruction
// that reads that register in the very next slot has to wait for one cycle.
// When stall is high the Program Counter and the IF/ID register are frozen and
// a bubble is pushed into the ID/EX register.
module hazard_unit(
    input  wire       id_ex_mem_read,
    input  wire [2:0] id_ex_rd,
    input  wire [2:0] if_id_rs1,
    input  wire [2:0] if_id_rs2,
    output wire       stall
);
    assign stall = id_ex_mem_read && (id_ex_rd != 3'd0) &&
                   ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));
endmodule
