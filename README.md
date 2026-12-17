<a name="top"></a>

<div align="center">

# 16-bit 5-Stage Pipelined Microprocessor

![Verilog](https://img.shields.io/badge/HDL-Verilog-1E88E5?style=for-the-badge)
![Vivado](https://img.shields.io/badge/AMD%20Vivado-2018.2-ED1C24?style=for-the-badge&logo=amd&logoColor=white)
![ISA](https://img.shields.io/badge/ISA-16--bit%20custom-283272?style=for-the-badge)
![Course](https://img.shields.io/badge/CEL--221-Computer%20Architecture%20%26%20Organization%20Lab-7C3AED?style=for-the-badge)
![Tests](https://img.shields.io/badge/tests-37%20checks%20in%205%20testbenches-brightgreen?style=for-the-badge)
![CPI](https://img.shields.io/badge/CPI-1.467-0076A8?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen?style=for-the-badge)

<img src="sim/waveform%20images/tb_pipeline%20regs%20expand.png" width="900" alt="Top level simulation with the register file expanded">

**Open Ended Lab, CEL-221, Fall 2026**
Department of Computer Engineering, Bahria University Islamabad

</div>

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Pipeline Architecture](#2-pipeline-architecture)
3. [Instruction Set](#3-instruction-set)
4. [Datapath and Control](#4-datapath-and-control)
5. [Hazard Handling](#5-hazard-handling)
6. [Design Decisions](#6-design-decisions)
7. [Repository Structure](#7-repository-structure)
8. [Verilog Modules](#8-verilog-modules)
9. [Tools and How to Run](#9-tools-and-how-to-run)
10. [Verification](#10-verification)
11. [Performance Evaluation](#11-performance-evaluation)
12. [Documentation](#12-documentation)
13. [Limitations and Future Work](#13-limitations-and-future-work)
14. [Author](#14-author)

<div align="right"><a href="#top">Back to top</a></div>

---

## 1. Project Overview

This project implements a 16-bit microprocessor with a five stage pipeline in Verilog HDL. Up to five instructions are in flight at the same time, and one instruction completes every clock cycle in the ideal case.

The interesting part of a pipelined processor is not the datapath, which is almost the same as a single cycle one. It is the extra hardware that makes the overlap safe: a forwarding unit, a hazard detection unit and the flush logic for branches. All three are implemented here and all three are shown working in simulation at the exact cycle where they are needed.

### Objectives

- Design a 16-bit datapath with five pipeline stages and four pipeline registers in Verilog HDL.
- Support ADD, SUB, AND, OR, LOAD, STORE, ADDI, BEQ and NOP.
- Resolve RAW data hazards with a forwarding unit so that no cycle is lost.
- Resolve the load-use hazard with a one cycle stall and a bubble.
- Resolve control hazards by flushing the instructions fetched on the wrong path.
- Verify every hazard unit on its own and the complete processor with self checking testbenches.

### At a Glance

| Property | Value |
| --- | --- |
| Architecture | 16-bit custom ISA |
| Data width | 16-bit |
| Pipeline stages | 5 (IF, ID, EX, MEM, WB) |
| Pipeline registers | 4 (IF/ID, ID/EX, EX/MEM, MEM/WB) |
| Instructions supported | 9 |
| Register file | 8 registers x 16-bit, R0 hardwired to zero |
| Memory organisation | Harvard, 64 words each, word addressed |
| Design modules | 10 Verilog files |
| Testbenches | 5 (4 unit level, 1 processor level) |
| Self checking assertions | 37, all passing |
| Branch resolved in | EX stage, predict not taken |
| Average CPI | 1.467 (1.200 excluding pipeline fill) |

<div align="right"><a href="#top">Back to top</a></div>

---

## 2. Pipeline Architecture

### The Five Stages

| Stage | Name | Work done in this stage |
| --- | --- | --- |
| **IF** | Instruction Fetch | Read the instruction at the current PC and compute PC + 1. |
| **ID** | Instruction Decode | Decode the opcode, read rs1 and rs2, sign extend the immediate and check for a load-use hazard. |
| **EX** | Execute | Select the operands through the forwarding muxes, run the ALU, decide the branch and compute the branch target. |
| **MEM** | Memory Access | Read or write data memory for LOAD and STORE. Other instructions pass straight through. |
| **WB** | Write Back | Write the ALU result or the loaded word back into the register file. |

Each stage uses a different part of the hardware, which is why they can overlap. The instruction memory is used only in IF and the data memory only in MEM, so a Harvard organisation with two separate memories lets both happen in the same cycle without a structural hazard.

The memory is word addressed, so the Program Counter counts 0, 1, 2 and not 0, 4, 8.

### Pipeline Registers

A pipeline register is a bank of flip flops between two stages. It holds everything the later stages still need: the data values, the register numbers and the control signals that have not been consumed yet. Control signals are produced once in ID and then travel with the instruction, which is why each register carries fewer control bits than the one before it.

| Register | Data fields | Control fields |
| --- | --- | --- |
| **IF/ID** | `instr`, `pc_plus1` | none |
| **ID/EX** | `pc_plus1`, `rdata1`, `rdata2`, `imm`, `rs1`, `rs2`, `rd` | `reg_write`, `alu_src`, `mem_read`, `mem_write`, `mem_to_reg`, `branch`, `alu_op` |
| **EX/MEM** | `alu_result`, `store_data`, `rd` | `reg_write`, `mem_read`, `mem_write`, `mem_to_reg` |
| **MEM/WB** | `alu_result`, `mem_data`, `rd` | `reg_write`, `mem_to_reg` |

Two of the registers accept extra control from the hazard logic:

- **IF/ID** can hold its value during a stall, or be flushed on a taken branch.
- **ID/EX** can be flushed, which replaces the instruction with a bubble. This happens both on a stall and on a taken branch.
- **EX/MEM** and **MEM/WB** always update, because an instruction that has reached the Memory stage must be allowed to finish.

A bubble is simply `16'h0000`, which decodes as NOP, so it writes neither a register nor memory.

### Cycle by Cycle Execution

The table below is taken straight from the console log of the top level simulation. It shows the instruction in the Execute stage on each clock edge, the ALU result it produces and the two forwarding selects chosen for it.

| Time | Instruction in EX | ALU result | `forward_a` | `forward_b` |
| --- | --- | --- | --- | --- |
| 30 ns | `ADDI R1, R0, 12` | 12 | `00` | `00` |
| 40 ns | `ADDI R2, R0, 10` | 10 | `00` | `00` |
| 50 ns | `ADD R3, R1, R2` | 22 | `01` | `10` |
| 60 ns | `SUB R4, R1, R2` | 2 | `00` | `01` |
| 70 ns | `AND R5, R1, R2` | 8 | `00` | `00` |
| 80 ns | `OR R6, R1, R2` | 14 | `00` | `00` |
| 90 ns | `ADD R7, R3, R4` | 24 | `00` | `00` |
| 100 ns | `SUB R7, R7, R2` | 14 | `10` | `00` |

Two rows are worth reading closely. At **50 ns** the instruction `ADD R3, R1, R2` needs R1 and R2 and neither has reached the register file yet, so R1 comes from MEM/WB (`01`) and R2 from EX/MEM (`10`). At **100 ns** the operand R7 comes from the instruction immediately before it, so `forward_a` is `10`.

<div align="right"><a href="#top">Back to top</a></div>

---

## 3. Instruction Set

Every instruction is sixteen bits wide and the top four bits are the opcode. Any opcode that is not listed decodes as a NOP.

| Opcode | Instruction | Format | Operation |
| --- | --- | --- | --- |
| `0000` | `NOP` | - | No operation, also the pipeline bubble |
| `0001` | `ADD` | R | `rd = rs1 + rs2` |
| `0010` | `SUB` | R | `rd = rs1 - rs2` |
| `0011` | `AND` | R | `rd = rs1 AND rs2` |
| `0100` | `OR` | R | `rd = rs1 OR rs2` |
| `0101` | `ADDI` | I | `rd = rs1 + immediate` |
| `0110` | `LOAD` | I | `rd = memory[rs1 + immediate]` |
| `0111` | `STORE` | S | `memory[rs1 + immediate] = rs2` |
| `1000` | `BEQ` | B | `if (rs1 == rs2) pc = pc + 1 + immediate` |

### Instruction Formats

| Format | 15 to 12 | 11 to 9 | 8 to 6 | 5 to 3 | 2 to 0 |
| --- | --- | --- | --- | --- | --- |
| R | opcode | rd | rs1 | rs2 | unused |
| I | opcode | rd | rs1 | immediate [5:0] | |
| S | opcode | rs2 | rs1 | offset [5:0] | |
| B | opcode | rs2 | rs1 | offset [5:0] | |

STORE and BEQ place their second source register in bits [11:9] rather than [5:3], because they have no destination register and they need the lower six bits for the offset. The decode stage selects the rs2 field according to the opcode and supplies R0 for every instruction that has no second source. Since R0 can never raise a hazard, this stops the forwarding and hazard units from reacting to bits that are not really a register field.

```verilog
wire r_type = (opcode == 4'b0001) || (opcode == 4'b0010) ||
              (opcode == 4'b0011) || (opcode == 4'b0100);
wire rs2_hi = (opcode == 4'b0111) || (opcode == 4'b1000);

wire [2:0] rs2_id = r_type ? instr_id[5:3] :
                    rs2_hi ? instr_id[11:9] : 3'd0;
```

<div align="right"><a href="#top">Back to top</a></div>

---

## 4. Datapath and Control

### Control Signals

The control unit is purely combinational. Every output is cleared before the case statement runs, so an unknown opcode produces a NOP and no latch is inferred.

| Instruction | `reg_write` | `alu_src` | `mem_read` | `mem_write` | `mem_to_reg` | `branch` | `alu_op` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `NOP` | 0 | 0 | 0 | 0 | 0 | 0 | `00` |
| `ADD` | 1 | 0 | 0 | 0 | 0 | 0 | `00` |
| `SUB` | 1 | 0 | 0 | 0 | 0 | 0 | `01` |
| `AND` | 1 | 0 | 0 | 0 | 0 | 0 | `10` |
| `OR` | 1 | 0 | 0 | 0 | 0 | 0 | `11` |
| `ADDI` | 1 | 1 | 0 | 0 | 0 | 0 | `00` |
| `LOAD` | 1 | 1 | 1 | 0 | 1 | 0 | `00` |
| `STORE` | 0 | 1 | 0 | 1 | 0 | 0 | `00` |
| `BEQ` | 0 | 0 | 0 | 0 | 0 | 1 | `01` |

<div align="center">
<img src="sim/waveform%20images/control_unit.png" width="820" alt="Control unit waveform">
<br><sub><i>Control unit testbench: every opcode and its control signals, ending with an invalid opcode that behaves as NOP</i></sub>
</div>

### ALU

The ALU is purely combinational. It takes two 16-bit operands and a 2-bit operation code and produces a 16-bit result together with a zero flag. The zero flag is a test of whether the result is zero, and it is what the branch logic uses to decide BEQ after the ALU has computed `rs1 - rs2`.

| `alu_op` | Operation | Used by |
| --- | --- | --- |
| `00` | ADD | `ADD`, `ADDI`, `LOAD` and `STORE` address |
| `01` | SUB | `SUB`, `BEQ` comparison |
| `10` | AND | `AND` |
| `11` | OR | `OR` |

<div align="center">
<img src="sim/waveform%20images/alu_16.png" width="820" alt="ALU waveform">
<br><sub><i>ALU testbench: all four operations, then the zero flag tested with equal and unequal operands</i></sub>
</div>

### Memory Organisation

| Property | Instruction memory | Data memory |
| --- | --- | --- |
| Size | 64 words | 64 words |
| Access | Read only | Read and write |
| Read timing | Combinational | Combinational, gated by `mem_read` |
| Write timing | Not applicable | Rising clock edge when `mem_write` is 1 |
| Initial contents | NOP everywhere, then the test program | All zero |
| Addressing | Word addressed, PC counts by 1 | Word addressed |

Filling the instruction memory with NOP before loading the program means the pipeline keeps fetching valid instructions past the end of the program instead of reading unknown values. Gating the data memory read with `mem_read` keeps `read_data` at zero for every instruction that is not a load, which also makes the waveform easier to read.

<div align="right"><a href="#top">Back to top</a></div>

---

## 5. Hazard Handling

A pipeline creates problems that a single cycle processor does not have. Because several instructions are in flight at once, an instruction may need a value that an earlier instruction has not written yet, or the processor may fetch instructions that turn out to be on the wrong side of a branch.

### 5.1 Data Hazards and Forwarding

A read after write hazard happens when an instruction reads a register that an earlier instruction is still in the process of writing. The register file writes in Write Back, which is two stages after Execute, so without help an instruction would read a stale value.

```
ADD R3, R1, R2      IF  ID  EX  MEM WB
SUB R4, R3, R1          IF  ID  EX  MEM WB
```

Here SUB reaches Execute in the same cycle in which ADD reaches Memory. The result of the ADD already exists at the output of EX/MEM even though it has not been written to the register file. The forwarding unit detects the match and sets the ALU input select to `10`, so the ALU takes the value from EX/MEM instead of from the register file. No cycle is lost.

```verilog
if (ex_mem_reg_write && (ex_mem_rd != 3'd0) && (ex_mem_rd == id_ex_rs1))
    forward_a = 2'b10;
else if (mem_wb_reg_write && (mem_wb_rd != 3'd0) && (mem_wb_rd == id_ex_rs1))
    forward_a = 2'b01;
else
    forward_a = 2'b00;
```

The EX/MEM test is written first, so it wins when both match. That is correct, because the instruction in MEM is newer than the instruction in WB and therefore holds the value the program expects. Checking that the destination is not R0 prevents a false forward from an instruction that writes the zero register, and checking `reg_write` prevents forwarding from a STORE, a BEQ or a bubble.

| Distance between instructions | Where the value is | Solution | Cost |
| --- | --- | --- | --- |
| 1 (ALU result) | EX/MEM register | Forward, select `10` | No stall |
| 2 | MEM/WB register | Forward, select `01` | No stall |
| 3 | Being written to the register file | Write first bypass inside the register file | No stall |
| 1 (load result) | Not ready yet | Stall one cycle, then forward | One cycle |

<div align="center">
<img src="sim/waveform%20images/forwarding_unit.png" width="820" alt="Forwarding unit waveform">
<br><sub><i>Forwarding unit testbench: both select signals respond to every combination of matching destination registers</i></sub>
</div>

### 5.2 Load-Use Hazard and Stalling

A load is different from an arithmetic instruction, because its result is not ready at the end of Execute. It comes out of data memory at the end of Memory. If the next instruction needs that value, there is nothing to forward at the moment it is required.

```
LOAD R1, 0(R0)      IF  ID  EX  MEM WB
ADD  R2, R1, R1         IF  ID  **  EX  MEM WB      (** = stall)
```

The hazard detection unit raises `stall` for one cycle:

```verilog
assign stall = id_ex_mem_read && (id_ex_rd != 3'd0) &&
               ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));
```

When `stall` is high the Program Counter and IF/ID hold their values, so the same instruction is decoded again in the next cycle, and ID/EX is flushed so that a bubble moves forward instead. One cycle later the load has reached MEM/WB and ordinary forwarding supplies the value.

The R0 test matters because a LOAD into R0 writes nothing, so stalling for it would waste a cycle for no reason.

The table below comes from the simulation and follows the three instructions involved in the stall.

| Instruction | Cycle 10 | Cycle 11 | Cycle 12 | Cycle 13 | Cycle 14 |
| --- | --- | --- | --- | --- | --- |
| `LOAD R1, 0(R0)` | ID | EX | MEM | WB | |
| `ADD R2, R1, R1` | IF | ID | ID | EX | MEM |
| `BEQ R1, R2, 2` | | IF | IF | ID | EX |
| Bubble inserted | | | EX | MEM | WB |

Note that `pc_out` holds the value 11 for two cycles, from 115 ns to 135 ns, which is the stall.

<div align="center">
<img src="sim/waveform%20images/tb_pipeline%20zoom%20110%20se%20150%20ns%20%28stall%29.png" width="880" alt="Load-use stall waveform">
<br><sub><i>Load-use stall: the PC and the fetched instruction are frozen for two cycles and a bubble passes through Execute</i></sub>
</div>

<div align="center">
<img src="sim/waveform%20images/hazard_unit.png" width="820" alt="Hazard detection unit waveform">
<br><sub><i>Hazard detection unit testbench: stall rises only for a true load-use dependency</i></sub>
</div>

### 5.3 Control Hazards and Flushing

When the processor fetches a branch it does not know whether the branch will be taken until the branch is resolved in Execute. By then two more instructions have already entered the pipeline. The policy used here is **predict not taken**.

If the branch is not taken the prediction was right and nothing has to be done. If the branch is taken, `branch_taken` goes high and three things happen in the same cycle:

1. The PC is loaded with the branch target instead of PC + 1.
2. IF/ID is flushed, which replaces the instruction fetched in that cycle with a bubble.
3. ID/EX is flushed, which turns the instruction that was in Decode into a bubble.

```
BEQ R1, R1, 2       IF  ID  EX  MEM WB
instruction A           IF  ID  --  (flushed, becomes a bubble)
instruction B               IF  --  (flushed, becomes a bubble)
target instruction              IF  ID  EX  MEM WB
```

```verilog
assign branch_taken  = ex_branch & zero;
assign branch_target = pc_plus1_ex + imm_ex;

wire id_ex_flush = stall | branch_taken;
```

The cost of a taken branch is two cycles. A branch that is not taken costs nothing.

The test program is written so that the two wrong path instructions both write 31 into a register that already holds a useful value. If the flush logic failed, R3 would end at 31 instead of 22 and R4 at 31 instead of 2. The final register check therefore proves that the flush actually works rather than assuming it.

| Cycle | Time | IF | ID | `branch_taken` | What happens |
| --- | --- | --- | --- | --- | --- |
| 14 | 150 ns | `8242` | `5c07` | 0 | The first BEQ compares 14 with 28, result 65522, so it is not taken |
| 15 | 160 ns | `561f` | `8242` | 0 | The second BEQ moves into Execute |
| 16 | 170 ns | `581f` | `561f` | **1** | Branch taken. IF/ID and ID/EX are both flushed and the PC loads 16 |
| 17 | 180 ns | `5a01` | `0000` | 0 | Decode holds a bubble and the target is being fetched |
| 19 | 200 ns | `0000` | `0000` | 0 | The target instruction executes and the ALU produces 1 |

<div align="center">
<img src="sim/waveform%20images/tb_pipeline%20zoom%20160%20se%20190%20ns%20%28branch%20flush%29.png" width="880" alt="Branch flush waveform">
<br><sub><i>Branch taken and flush: 561f is removed before it executes and 581f never reaches Decode at all</i></sub>
</div>

<div align="right"><a href="#top">Back to top</a></div>

---

## 6. Design Decisions

Several choices had to be made that the specification leaves open. They were fixed before coding started and followed in every module, so the design stayed consistent.

| Decision | Reason | Module |
| --- | --- | --- |
| Branches are resolved in the Execute stage, predict not taken. | The operands already pass through the forwarding muxes and the ALU already computes `rs1 - rs2`, so no extra comparator and no forwarding path into Decode is needed. The penalty is a fixed two cycles. | `pipeline_top` |
| Forwarding from EX/MEM (select `10`) and MEM/WB (select `01`), with EX/MEM given priority. | Removes the stall for every dependency on an ALU result. EX/MEM holds the newer value, so it must win. | `forwarding_unit` |
| R0 is never forwarded and `reg_write` is always checked. | R0 is permanently zero, and a STORE, a BEQ or a bubble writes no register, so none of them may cause a forward. | `forwarding_unit` |
| The forwarding multiplexers sit **before** the immediate multiplexer. | A STORE can then use a forwarded value as its store data, not only as an address operand. Cycle 10 of the simulation confirms this path is used. | `pipeline_top` |
| The register file writes on the rising edge and bypasses the write value to its read ports. | Covers a dependency three instructions apart without a third forwarding path from WB into ID. | `reg_file` |
| A load-use hazard causes a one cycle stall and a bubble, and a LOAD into R0 never stalls. | Load data is not ready in time for forwarding. A LOAD into R0 writes nothing, so a stall for it would be wasted. | `hazard_unit` |
| `id_ex_flush` is the OR of `stall` and `branch_taken`. | A bubble has to enter Execute in both situations, so one signal covers both. | `pipeline_top` |
| Every control signal is given a default before the case statement. | An unknown opcode behaves exactly like a NOP and no latch is inferred. | `control_unit` |
| Separate instruction and data memories (Harvard). | IF and MEM work in the same cycle without a structural hazard. | `instr_mem`, `data_mem` |
| All connections use named ports, one module per file. | Keeps the top level readable and prevents a silent mistake if a port order ever changes. Each block can be reused on its own. | all |

<div align="right"><a href="#top">Back to top</a></div>

---

## 7. Repository Structure

```
SHOAIB_032_CAO_OEL_16BIT_PIPELINED_PROCESSOR/
├── rtl/                          10 Verilog design modules
├── tb/                           5 Verilog testbenches
├── sim/
│   ├── Tcl Console/              Vivado console output screenshots
│   ├── waveform files/           Vivado waveform configuration files (.wcfg)
│   └── waveform images/          Vivado waveform screenshots
├── docs/
│   ├── Lab report OEL 032.pdf    Full lab journal for this open ended lab
│   └── Lab-14-OEL.pdf            The original lab manual
├── vivado/
│   └── CAO_OEL_14/               Complete AMD Vivado project
├── README.md
└── readme.txt
```

<div align="right"><a href="#top">Back to top</a></div>

---

## 8. Verilog Modules

The processor is built from ten Verilog files. Nine are components and the tenth is the top module that wires them together.

| Module | Stage | Function |
| --- | --- | --- |
| [`pc.v`](rtl/pc.v) | IF | Program Counter. Holds its value on a stall and loads the branch target on a taken branch. |
| [`instr_mem.v`](rtl/instr_mem.v) | IF | Read only memory, 64 words, filled with NOP and then the test program. |
| [`control_unit.v`](rtl/control_unit.v) | ID | Decodes the opcode into the seven control signals. |
| [`reg_file.v`](rtl/reg_file.v) | ID / WB | 8 registers, two read ports, one write port, R0 fixed at zero, write first bypass. |
| [`hazard_unit.v`](rtl/hazard_unit.v) | ID | Detects the load-use hazard and raises `stall` for one cycle. |
| [`alu16.v`](rtl/alu16.v) | EX | 16-bit ALU. Performs ADD, SUB, AND and OR, and produces the zero flag. |
| [`forwarding_unit.v`](rtl/forwarding_unit.v) | EX | Chooses where each ALU operand comes from: register file, EX/MEM or MEM/WB. |
| [`data_mem.v`](rtl/data_mem.v) | MEM | Read and write memory for LOAD and STORE, 64 words. |
| [`pipeline_regs.v`](rtl/pipeline_regs.v) | all | The four pipeline registers. IF/ID supports hold and flush, ID/EX supports flush. |
| [`pipeline_top.v`](rtl/pipeline_top.v) | all | Top level. Connects the nine modules, the forwarding muxes, the write back mux and the branch logic. |

The multiplexers of the datapath, which are the two forwarding muxes, the ALUSrc mux and the write back mux, are written as continuous assignments inside the top module rather than as separate modules, because each one is a single line of logic.

<div align="right"><a href="#top">Back to top</a></div>

---

## 9. Tools and How to Run

| Tool | Version | Purpose |
| --- | --- | --- |
| AMD Vivado | 2018.2 | Verilog coding, elaboration and XSim simulation |
| Vivado Simulator (XSim) | Bundled | Behavioural simulation, waveform viewing and Tcl console output |

### Running the Full Processor Simulation

1. Open **Vivado**.
2. Open the project file `vivado/CAO_OEL_14/CAO_OEL_14.xpr`.
3. In the **Simulation Sources** panel, right click `tb_pipeline` and choose **Set as Top**.
4. Click **Run Simulation** then **Run Behavioral Simulation**.
5. In the Tcl Console, add the signals and run for 300 ns:

   ```tcl
   remove_wave [get_waves *]
   add_wave /tb_pipeline/clk
   add_wave /tb_pipeline/reset
   add_wave -radix unsigned /tb_pipeline/DUT/pc_out
   add_wave -radix hex      /tb_pipeline/DUT/instr_if
   add_wave -radix hex      /tb_pipeline/DUT/instr_id
   add_wave /tb_pipeline/DUT/stall
   add_wave /tb_pipeline/DUT/branch_taken
   add_wave -radix bin      /tb_pipeline/DUT/forward_a
   add_wave -radix bin      /tb_pipeline/DUT/forward_b
   add_wave -radix unsigned /tb_pipeline/DUT/alu_result
   add_wave -radix unsigned /tb_pipeline/DUT/RF/regs
   restart
   run 300 ns
   ```

6. The Tcl Console prints one line per clock cycle, followed by the final check:

   ```
   =============== FINAL ARCHITECTURAL STATE ===============
     PASS  R1 = 14
     PASS  R2 = 28
     PASS  R3 = 22
     PASS  R4 = 2
     PASS  R5 = 1
     PASS  R6 = 7
     PASS  R7 = 14
     PASS  dmem[0] = 14
   =============== ALL CHECKS PASSED ===============
   ```

### Running a Unit Testbench

Set the matching testbench as the simulation top, for example `tb_alu16`, close any running simulation, and run the behavioral simulation again. The unit testbenches have no clock and change their inputs every ten nanoseconds, so `run 100 ns` is enough. Each one prints its own pass and fail count.

The saved waveform settings for all five testbenches are in [`sim/waveform files/`](sim/waveform%20files).

<div align="right"><a href="#top">Back to top</a></div>

---

## 10. Verification

Verification was carried out at two levels. Each hazard unit was tested on its own before the processor was tested as a whole, so that a failure at the top level could never be blamed on a block that had not been checked.

Every testbench is **self checking**. It holds the expected value for each case, compares it against the design and prints PASS or FAIL. The result therefore does not depend on reading values out of a waveform correctly, which is where mistakes usually creep in.

### 10.1 Why One Testbench Was Not Enough

A top level testbench shows that the processor runs, but it cannot prove the hazard logic is correct, because several important cases never appear in an ordinary program. Those cases are exactly the ones where a careless design would still seem to work:

| Case | Appears in the test program? | Why it matters |
| --- | --- | --- |
| The same register held by EX/MEM and MEM/WB at once | No | If the priority is wrong, the older value is forwarded |
| Destination is R0 | No | R0 is always zero, so forwarding it gives the wrong data |
| `reg_write` low, as in STORE or BEQ | No | An instruction that writes no register must not forward |
| LOAD whose destination is R0 | No | Stalling for it would waste a cycle for nothing |

Four unit testbenches were written to reach these cases directly.

### 10.2 Unit Level Verification

| Testbench | Module under test | Checks | What is covered |
| --- | --- | --- | --- |
| [`tb_alu16`](tb/tb_alu16.v) | `alu16` | 6 | All four operations and the zero flag, with equal and unequal operands |
| [`tb_control_unit`](tb/tb_control_unit.v) | `control_unit` | 10 | All nine opcodes plus an invalid opcode |
| [`tb_forwarding_unit`](tb/tb_forwarding_unit.v) | `forwarding_unit` | 7 | Both paths, priority, R0, `reg_write` low |
| [`tb_hazard_unit`](tb/tb_hazard_unit.v) | `hazard_unit` | 6 | Load-use on rs1 and rs2, plus three cases that must **not** stall |
| **Subtotal** | | **29** | **All pass** |

<table>
<tr>
<td align="center" width="50%"><img src="sim/Tcl%20Console/alu.png" width="100%"><br><sub><b>tb_alu16</b></sub></td>
<td align="center" width="50%"><img src="sim/Tcl%20Console/control_unit.png" width="100%"><br><sub><b>tb_control_unit</b></sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="sim/Tcl%20Console/forwarding_unit.png" width="100%"><br><sub><b>tb_forwarding_unit</b></sub></td>
<td align="center" width="50%"><img src="sim/Tcl%20Console/hazard_unit.png" width="100%"><br><sub><b>tb_hazard_unit</b></sub></td>
</tr>
</table>

The single most important line in all of this output is `PASS priority EX over WB : fwdA=10 fwdB=00`, which proves the ordering of the two if statements inside the forwarding unit.

### 10.3 Processor Level Verification

The testbench [`tb_pipeline.v`](tb/tb_pipeline.v) drives a clock with a ten nanosecond period, prints the state of the pipeline on every falling edge and checks the final architectural state after 300 ns.

#### Test Program

| Addr | Hex | Instruction | What it tests |
| --- | --- | --- | --- |
| 0 | `520C` | `ADDI R1, R0, 12` | Immediate addition |
| 1 | `540A` | `ADDI R2, R0, 10` | Immediate addition |
| 2 | `1650` | `ADD R3, R1, R2` | RAW on both operands, from two different stages |
| 3 | `2850` | `SUB R4, R1, R2` | RAW from MEM/WB |
| 4 | `3A50` | `AND R5, R1, R2` | Logical AND |
| 5 | `4C50` | `OR R6, R1, R2` | Logical OR |
| 6 | `1EE0` | `ADD R7, R3, R4` | Uses two results produced earlier |
| 7 | `2FD0` | `SUB R7, R7, R2` | RAW from EX/MEM on the same register |
| 8 | `7E00` | `STORE R7, 0(R0)` | Store with forwarded store data |
| 9 | `6200` | `LOAD R1, 0(R0)` | Load from the address just written |
| 10 | `1448` | `ADD R2, R1, R1` | **Load-use hazard**, forces one stall |
| 11 | `8442` | `BEQ R1, R2, 2` | Branch not taken, 14 is not 28 |
| 12 | `5C07` | `ADDI R6, R0, 7` | Executes because the branch above was not taken |
| 13 | `8242` | `BEQ R1, R1, 2` | **Branch taken**, target is address 16 |
| 14 | `561F` | `ADDI R3, R0, 31` | Wrong path instruction, must be flushed |
| 15 | `581F` | `ADDI R4, R0, 31` | Wrong path instruction, must be flushed |
| 16 | `5A01` | `ADDI R5, R0, 1` | Branch target |

#### Final Architectural State

| Location | Expected | Produced by | Result |
| --- | --- | --- | --- |
| `R1` | 14 | `LOAD R1, 0(R0)` | PASS |
| `R2` | 28 | `ADD R2, R1, R1` after the stall | PASS |
| `R3` | 22 | `ADD R3, R1, R2`, **not** overwritten by the flushed instruction | PASS |
| `R4` | 2 | `SUB R4, R1, R2`, **not** overwritten by the flushed instruction | PASS |
| `R5` | 1 | `ADDI R5, R0, 1` at the branch target | PASS |
| `R6` | 7 | `ADDI R6, R0, 7` after the branch that was not taken | PASS |
| `R7` | 14 | `SUB R7, R7, R2` using a forwarded operand | PASS |
| `dmem[0]` | 14 | `STORE R7, 0(R0)` with forwarded store data | PASS |
| **Subtotal** | | | **8 PASS** |

Across the five testbenches that is **37 checks, all passing**.

![Processor testbench console output](sim/Tcl%20Console/pipeline.png)

### 10.4 Waveform Inspection

Waveform inspection was used alongside the self checking output, because a waveform shows how the result was reached and not only whether it is correct.

<div align="center">
<img src="sim/waveform%20images/tb_pipeline%20full%20view%200%20se%20200%20ns.png" width="900" alt="Top level simulation full view">
<br><sub><i>Full run. The instruction in IF and in ID move one slot per cycle, interrupted only by the stall pulse after 115 ns and the branch_taken pulse after 165 ns</i></sub>
</div>

<div align="center">
<img src="sim/waveform%20images/tb_pipeline%20zoom%200%20se%2070%20ns%20%28forwarding%29.png" width="900" alt="Forwarding waveform">
<br><sub><i>Forwarding in the first instructions. At 45 ns the ALU produces 22 with forward_a at 01 and forward_b at 10, so both operands are forwarded from different stages at the same time</i></sub>
</div>

Reading the full waveform of the test program:

- `instr_if` and `instr_id` carry the same values one cycle apart, which is the IF/ID pipeline register in action.
- `alu_result` produces `12, 10, 22, 2, 8, 14, 24, 14`, matching the first eight instructions by hand calculation.
- `pc_out` holds the value 11 for two cycles, which is the load-use stall.
- `branch_taken` is high for exactly one cycle at 170 ns, and `instr_id` shows `0000` on the next cycle, which is the bubble left by the flush.
- In the expanded `regs` array, R3 stays at `0016` and R4 stays at `0002` to the end of the run, which is the direct proof that the two wrong path instructions never executed.

All five waveform configurations and nine screenshots are in [`sim/waveform files/`](sim/waveform%20files) and [`sim/waveform images/`](sim/waveform%20images).

<div align="right"><a href="#top">Back to top</a></div>

---

## 11. Performance Evaluation

### 11.1 Cycle Count Rule

The number of cycles the program takes follows a simple rule. One cycle is needed per instruction, four more are needed to fill the pipeline before the first instruction completes, one is added for every stall and two for every taken branch.

```
C = N + 4 + S + 2B

CPI = C / N = 1 + (4 + S + 2B) / N
```

Where `N` is the number of instructions executed, `S` the number of stall cycles, `B` the number of taken branches and `C` the total cycle count.

### 11.2 Measured Result

| Quantity | Symbol | Value |
| --- | --- | --- |
| Instructions executed | `N` | 15 |
| Pipeline fill | | 4 |
| Load-use stalls | `S` | 1 |
| Taken branches | `B` | 1 |
| Total cycles | `C` | 22 |
| **CPI** | `C / N` | **1.467** |
| CPI excluding the one time pipeline fill | | 1.200 |

The rule was checked against the simulation. The last register write, `R5 = 0001`, happens at 225 ns, which is exactly the 22nd clock cycle, so the measured count agrees with the rule.

### 11.3 Where the Extra Cycles Go

| Category | Cycles | Share |
| --- | --- | --- |
| Useful instruction execution | 15 | 68.2% |
| Pipeline fill | 4 | 18.2% |
| Branch flush (2 cycles per taken branch) | 2 | 9.1% |
| Load-use stall | 1 | 4.5% |
| **Total** | **22** | **100.0%** |

Six separate RAW hazards appear in a program of only fifteen instructions and **not one of them costs a cycle**, because forwarding handles them all. The remaining overhead comes from the pipeline fill, which is paid once, and from the branch, which is the largest avoidable cost. This points at where the design would be improved first.

### 11.4 Hazards Observed in the Run

| Cycle | Time | Instruction in EX | `fwdA` | `fwdB` | Where the operand came from |
| --- | --- | --- | --- | --- | --- |
| 4 | 50 ns | `ADD R3, R1, R2` | `01` | `10` | R1 from MEM/WB, R2 from EX/MEM |
| 5 | 60 ns | `SUB R4, R1, R2` | `00` | `01` | R2 from MEM/WB |
| 9 | 100 ns | `SUB R7, R7, R2` | `10` | `00` | R7 from EX/MEM, one instruction ahead |
| 10 | 110 ns | `STORE R7, 0(R0)` | `00` | `10` | Store data forwarded, not the address |
| 13 | 140 ns | `ADD R2, R1, R1` | `01` | `01` | Loaded R1 from MEM/WB, both operands |
| 14 | 150 ns | `BEQ R1, R2, 2` | `00` | `10` | R2 from EX/MEM, newest value used |

Cycle 10 is worth a second look, because the forwarded value is the data being stored rather than an ALU operand. This works only because the forwarding multiplexers were placed before the immediate multiplexer in the Execute stage.

<div align="right"><a href="#top">Back to top</a></div>

---

## 12. Documentation

| Document | Description |
| --- | --- |
| [Lab Report](docs/Lab%20report%20OEL%20032.pdf) | Full lab journal: theory, design, all code with explanation, simulation results and hazard analysis |
| [Lab Manual](docs/Lab-14-OEL.pdf) | The original open ended lab task and grading rubric |
| [readme.txt](readme.txt) | Plain text submission note listing the deliverables |

### Required Deliverables and Where They Are

| Deliverable from the lab manual | Where it is implemented |
| --- | --- |
| Pipeline registers between each stage | [`rtl/pipeline_regs.v`](rtl/pipeline_regs.v): `IF_ID_reg`, `ID_EX_reg`, `EX_MEM_reg`, `MEM_WB_reg` |
| Forwarding unit | [`rtl/forwarding_unit.v`](rtl/forwarding_unit.v): drives `forward_a` and `forward_b` |
| Hazard detection unit | [`rtl/hazard_unit.v`](rtl/hazard_unit.v): raises `stall` on a load-use dependency |
| Stall control logic | [`rtl/pipeline_top.v`](rtl/pipeline_top.v): `pc_write = ~stall`, IF/ID `write_en = ~stall`, `id_ex_flush` is `stall` OR `branch_taken` |
| Branch handling logic | [`rtl/pipeline_top.v`](rtl/pipeline_top.v): `branch_taken = ex_branch & zero`, `branch_target = pc_plus1_ex + imm_ex`, flush of IF/ID and ID/EX |

<div align="right"><a href="#top">Back to top</a></div>

---

## 13. Limitations and Future Work

### Current Limitations

- **Instruction set.** Only the nine instructions listed in Section 3 are decoded. There is no jump, no way to call a routine, no shifts and no set-less-than. Any unsupported opcode is treated as a NOP rather than raising an illegal instruction exception.
- **Memory size.** Both memories hold 64 words, which is enough for the test program but not for larger code.
- **Immediate width.** The immediate field is only six bits, which limits both the constant range and the branch distance.
- **Word access only.** The memory is word addressed, so byte and halfword access is not possible.
- **Branch penalty.** Branches are resolved in Execute, which costs two cycles on every taken branch. This is the largest avoidable source of overhead in the design.
- **No exceptions or interrupts.** There is no trap handling and no privileged mode.
- **Simulation only.** The design has been verified in behavioural simulation. It has not been synthesised for an FPGA board, so there is no measured maximum clock frequency or resource usage.

### Future Improvements

1. **Resolve branches in Decode.** This would halve the two cycle branch penalty. It needs a separate comparator in ID with its own forwarding paths.
2. **Add a branch predictor.** A simple two bit predictor would remove most of the penalty inside loops.
3. **Extend the instruction set** with jumps, shifts and set-less-than.
4. **Widen the immediate field** so that longer branch distances and larger constants are possible.
5. **Synthesise for an FPGA** to obtain a real maximum clock frequency and resource usage instead of simulation only results.

<div align="right"><a href="#top">Back to top</a></div>

---

## 14. Author

| Name | Enrollment Number |
| --- | --- |
| Muhammad Shoaib | 09-132242-032 |

**Course:** CEL-221 Computer Architecture and Organization Lab (Open Ended Lab)
**Instructor:** Engr. Muhammad Huzaifa
**Mapped CLO:** CLO-2 (P5)
**Class:** BCE-5
**Department:** Computer Engineering
**University:** Bahria University, H-11 Campus Islamabad

<div align="right"><a href="#top">Back to top</a></div>

---

## References

1. D. A. Patterson and J. L. Hennessy, *Computer Organization and Design RISC-V Edition: The Hardware Software Interface*, 2nd ed., Morgan Kaufmann, 2020.
2. S. L. Harris and D. Harris, *Digital Design and Computer Architecture: RISC-V Edition*, Morgan Kaufmann, 2022.
3. S. Palnitkar, *Verilog HDL: A Guide to Digital Design and Synthesis*, 2nd ed., Prentice Hall, 2003.
4. AMD, *Vivado Design Suite User Guide: Logic Simulation (UG900)*.

---

<p align="center">
This project was developed as an open ended lab for Computer Architecture and Organization Lab at Bahria University Islamabad.
</p>
