==============================================================================
 CEL-221  COMPUTER ARCHITECTURE AND ORGANIZATION LAB
 LAB 14 (OPEN ENDED LAB)
 16-bit 5-Stage Pipelined Microprocessor in Verilog
 with Stalling and Data Forwarding
==============================================================================

STUDENT DETAILS
------------------------------------------------------------------------------
 Name          : Muhammad Shoaib
 Enrollment No : 09-132242-32
 Class         : BCE-5
 Department    : Computer Engineering
 University    : Bahria University, Islamabad Campus
 Course        : CEL-221 Computer Architecture and Organization Lab
 Instructor    : Engr. Muhammad Huzaifa
 CLO           : CLO-2 (P5)
 Tools         : Verilog HDL, Xilinx Vivado (Vivado Simulator, XSim)


1. PROJECT OVERVIEW
------------------------------------------------------------------------------
This is an open ended lab. The task is to design a 16-bit processor with a
5-stage pipeline and to handle hazards in hardware:

   IF  ->  ID  ->  EX  ->  MEM  ->  WB
   (Fetch, Decode, Execute, Memory access, Write back)

The design supports these instructions:
   ADD, SUB, AND, OR, LOAD, STORE, ADDI, BEQ, NOP

The processor handles three kinds of hazards:
   - RAW (data) hazard    : solved by data forwarding
   - Load-use hazard      : solved by a one cycle stall (pipeline freeze)
   - Control hazard (BEQ) : solved by flushing the wrongly fetched instructions

The design is verified by simulation. Every testbench checks its own results
and prints PASS or FAIL in the Tcl Console, and the waveforms are saved too.


2. FOLDER STRUCTURE
------------------------------------------------------------------------------
 Lab14_OEL_MuhammadShoaib
 |
 +-- docs        Lab manual (Lab-14-OEL.pdf)
 |
 +-- rtl         Verilog design files (10 modules)
 |
 +-- tb          Testbenches (5 files)
 |
 +-- sim         Simulation evidence
 |    +-- Tcl Console        Console output screenshots (PASS messages)
 |    +-- waveform files     Saved Vivado waveform configs (.wcfg)
 |    +-- waveform images    Waveform screenshots
 |
 +-- vivado      Complete Vivado project folder (CAO_OEL_14)


3. DESIGN FILES (folder: rtl)
------------------------------------------------------------------------------
 File                 Module(s)                  Purpose
 -------------------  -------------------------  ------------------------------
 pipeline_top.v       pipeline_top               Top module. Connects all
                                                 stages, pipeline registers,
                                                 forwarding and hazard units.
 pc.v                 pc                         Program counter. Supports
                                                 hold (stall) and branch jump.
 instr_mem.v          instr_mem                  Instruction memory (64 words).
                                                 Contains the test program.
 reg_file.v           reg_file                   8 registers of 16 bits. R0 is
                                                 always zero. Write-then-read
                                                 bypass inside the register file.
 control_unit.v       control_unit               Decodes the opcode and gives
                                                 the control signals.
 alu16.v              alu16                      16-bit ALU (ADD, SUB, AND, OR)
                                                 with a zero flag for BEQ.
 data_mem.v           data_mem                   Data memory (64 words) for
                                                 LOAD and STORE.
 pipeline_regs.v      IF_ID_reg, ID_EX_reg,      The four pipeline registers.
                      EX_MEM_reg, MEM_WB_reg     IF/ID and ID/EX have stall and
                                                 flush inputs.
 forwarding_unit.v    forwarding_unit            Selects the ALU inputs from
                                                 EX/MEM or MEM/WB to avoid RAW
                                                 hazards.
 hazard_unit.v        hazard_unit                Detects the load-use hazard
                                                 and gives the stall signal.


4. LAB DELIVERABLES AND WHERE TO FIND THEM
------------------------------------------------------------------------------
 Deliverable (from the lab manual)   Where it is implemented
 ---------------------------------   -----------------------------------------
 Pipeline registers                  rtl/pipeline_regs.v
                                     (IF/ID, ID/EX, EX/MEM, MEM/WB)

 Forwarding unit                     rtl/forwarding_unit.v
                                     (EX/MEM to EX and MEM/WB to EX bypass.
                                     EX/MEM has priority. R0 is never
                                     forwarded.)

 Hazard detection unit               rtl/hazard_unit.v
                                     (detects the load-use hazard)

 Stall control logic                 rtl/hazard_unit.v gives the stall signal.
                                     rtl/pipeline_top.v uses it to:
                                       - stop the PC        (pc_write = ~stall)
                                       - freeze IF/ID       (write_en = ~stall)
                                       - insert a bubble in ID/EX
                                         (flush = stall | branch_taken)

 Branch handling logic               rtl/pipeline_top.v
                                       branch_taken  = ex_branch & zero
                                       branch_target = pc_plus1_ex + imm_ex
                                     rtl/pc.v loads the branch target.
                                     rtl/pipeline_regs.v flushes IF/ID and
                                     ID/EX when the branch is taken.
                                     (Branch is decided in EX stage, so a taken
                                     branch removes 2 wrong instructions.)

 Simulation waveform analysis        sim/waveform images and sim/Tcl Console


5. INSTRUCTION FORMAT (16 bit)
------------------------------------------------------------------------------
 Opcode map:
   0000 NOP    0001 ADD    0010 SUB    0011 AND    0100 OR
   0101 ADDI   0110 LOAD   0111 STORE  1000 BEQ

 R-type (ADD, SUB, AND, OR):
   [15:12] opcode | [11:9] rd | [8:6] rs1 | [5:3] rs2 | [2:0] unused

 I-type (ADDI, LOAD):
   [15:12] opcode | [11:9] rd | [8:6] rs1 | [5:0] signed immediate

 STORE and BEQ:
   [15:12] opcode | [11:9] rs2 | [8:6] rs1 | [5:0] signed offset


6. TEST PROGRAM (stored in instr_mem.v)
------------------------------------------------------------------------------
 Addr  Hex   Instruction          What it tests
 ----  ----  -------------------  ---------------------------------------
  0    520C  ADDI R1,R0,12
  1    540A  ADDI R2,R0,10
  2    1650  ADD  R3,R1,R2        Forwarding from EX/MEM and MEM/WB
  3    2850  SUB  R4,R1,R2        Forwarding from MEM/WB
  4    3A50  AND  R5,R1,R2
  5    4C50  OR   R6,R1,R2
  6    1EE0  ADD  R7,R3,R4
  7    2FD0  SUB  R7,R7,R2        Forwarding from EX/MEM
  8    7E00  STORE R7,0(R0)       Store data forwarding
  9    6200  LOAD R1,0(R0)
 10    1448  ADD  R2,R1,R1        Load-use hazard, one cycle stall
 11    8442  BEQ  R1,R2,2         Branch not taken
 12    5C07  ADDI R6,R0,7
 13    8242  BEQ  R1,R1,2         Branch taken, jumps to address 16
 14    561F  ADDI (flushed)       Wrong path instruction
 15    581F  ADDI (flushed)       Wrong path instruction
 16    5A01  ADDI R5,R0,1         Branch target


7. TESTBENCHES (folder: tb)
------------------------------------------------------------------------------
 File                   Tests
 ---------------------  -----------------------------------------------------
 tb_pipeline.v          Full processor. Prints a log for every clock cycle
                        and checks the final registers and memory.
 tb_alu16.v             ADD, SUB, AND, OR and the zero flag (6 cases)
 tb_control_unit.v      Control signals for every opcode (10 cases)
 tb_forwarding_unit.v   Forwarding, priority, R0 and reg_write cases (7 cases)
 tb_hazard_unit.v       Stall and no-stall cases (6 cases)

 Clock period is 10 ns. All testbenches are self checking (37 checks in total).


8. HOW TO RUN
------------------------------------------------------------------------------
 1. Open vivado/CAO_OEL_14/CAO_OEL_14.xpr in Vivado.
 2. In Simulation Sources (sim_1), right click a testbench and choose
    "Set as Top".
 3. Click Run Simulation > Run Behavioral Simulation.
 4. Read the PASS or FAIL lines in the Tcl Console.
 5. Close the simulation before running the next testbench.

 For tb_pipeline use "run 300 ns" in the Tcl Console.
 The saved waveform settings are in sim/waveform files.


9. RESULTS
------------------------------------------------------------------------------
 Final register values after tb_pipeline (all checks PASS):
   R1 = 14   R2 = 28   R3 = 22   R4 = 2   R5 = 1   R6 = 7   R7 = 14
   Data memory word 0 = 14

 Hazards seen in the waveform (tb_pipeline):
   Time          Event
   ------------  ---------------------------------------------------------
   45 to 55 ns   Forwarding on both inputs (forward_a = 01, forward_b = 10)
   55 to 65 ns   Forwarding from MEM/WB (forward_b = 01)
   95 to 105 ns  Forwarding from EX/MEM (forward_a = 10)
   115 to 135 ns Load-use stall. PC stays at 11 for two cycles (stall = 1)
   135 to 145 ns Forwarding of the loaded value (both inputs = 01)
   165 to 175 ns Branch taken. Two wrong path instructions are flushed
   175 ns        Bubble in ID stage, then execution continues at address 16

 The register values R3 = 22 and R4 = 2 prove that the flush works. Without
 the flush the wrong path instructions would change them.


10. SIMULATION EVIDENCE (folder: sim)
------------------------------------------------------------------------------
 Tcl Console       : ALU.png, CONTROL UNIT.png, forwarding_unit.png,
                     hazard_unit.png, pipeline.png
 Waveform files    : one .wcfg file for each testbench
 Waveform images   : alu_16.png, control_unit.png, forwarding_unit.png,
                     hazard_unit.png, and for tb_pipeline: full view
                     (0 to 200 ns), zoom 0 to 70 ns (forwarding),
                     zoom 110 to 150 ns (stall), zoom 160 to 190 ns
                     (branch flush), and registers expanded


11. VIVADO PROJECT (folder: vivado)
------------------------------------------------------------------------------
 The vivado folder is the complete Vivado project (CAO_OEL_14). It is included
 so that the whole work can be opened and simulated directly. The Verilog
 sources used in the project are the same files given in rtl and tb.

==============================================================================
 Submitted by: Muhammad Shoaib (09-132242-32)
==============================================================================
