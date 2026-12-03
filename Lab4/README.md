# Lab 4 – Building a RISC-V CPU Core in TL-Verilog (Makerchip)

Hands-on lab from the **Redwood EDA / Makerchip** course. In Lab 4 we stop building small circuits and build a real **RISC-V (RV32I) CPU core** in **Transaction-Level Verilog (TL-Verilog)**, one block at a time: next PC, instruction fetch, instruction decode, register file, ALU, branches and a testbench. Every block is checked in the Makerchip IDE using the diagram, waveform, log and the CPU visualization (VIZ).

**Tool:** [Makerchip IDE](https://makerchip.com) (browser based, no install)
**Language:** TL-Verilog (with the course `m4` macros such as `m4+imem(...)`, `m4+rf(...)`, `m4+cpu_viz(...)`)
**Result:** The finished CPU runs a program that adds the numbers `1` to `9`, and register `x10` ends with the value `45`.

---

## Repository structure

This README lives in the `Lab4` folder and all screenshots are in the `Micro_architure` folder next to it:

```
RISCV/
└── Lab4/
    ├── README.md
    └── Micro_architure/   # question slides (..._ques_...) and my Makerchip answers (..._ans_... / ..._soln_...)
```

---

## Part 1 – Theory

### Example RISC-V block diagram

<p align="center"><img src="Micro_architure/RISCV_blockdiagram.png" alt="Example RISC-V block diagram" width="450"></p>

The CPU is built from a few simple blocks. Each exercise in this lab builds one of them.

| Block | What it does |
|-------|--------------|
| **PC** (with MUX and `+1`) | Holds the address of the current instruction. The MUX picks `PC + 1 instruction` (normal flow) or the **branch target** (`br. target`). |
| **IMem Rd** | Instruction memory. Reads the instruction at the PC. |
| **Dec** | Decoder. Splits the instruction into fields (`rs1`, `rs2`, `rd`, `funct3`, ...), finds the instruction type and forms the immediate. |
| **RF Rd** | Register file read. Reads the two source registers. |
| **ALU** | Does the arithmetic/logic (add, subtract, compare, ...). |
| **DMem Rd/Wr** | Data memory for loads and stores. The address is base register + offset (the small adder below the register file). |
| **RF Wr** | Register file write. Writes the result (ALU result or loaded data, chosen by a MUX) back into register `rd`. |

In our TL-Verilog CPU these blocks are spread over pipeline stages. From the diagrams in this lab:

| Stage | Work done |
|-------|-----------|
| `@0` | `$reset`, next `$pc` |
| `@1` | Instruction memory read (`/imem`), register file read macro |
| `@2` | `$instr` captured, instruction decode (`$is_*_instr`, `$imm`, `$rs1`, `$rs2`, `$rd`, ...) |
| `@3` | Register file read data |
| `@4` | ALU result, branch condition, register file write enable |
| `@5`, `@6` | Register file (`/xreg[31:0]`) update |

### Arrays – what is inside?

<p align="center"><img src="Micro_architure/lab4_array.png" alt="Arrays - what is inside" width="450"></p>

The register file is an **array** of 32 registers. The slide shows a low-level view of a **1-read, 1-write array**:
- Inputs: `$reset`, `$wr_en`, `$wr_index`, `$wr_data`, `$rd_en`, `$rd_index`. Output: `$rd_data`.
- Every element has its own storage `$value` (a flip-flop).
- On **reset** the element is loaded with `0`. On a **write**, only the element whose index matches `$wr_index` (the `==` block and the AND with `$wr_en`) takes `$wr_data`; all others **hold** their old value.
- On a **read**, a big MUX picks the element selected by `$rd_index` and sends it to `$rd_data`.

Our register file is the same idea with **2 read ports and 1 write port**, which is what a RISC-V instruction needs (two source registers, one destination).

---

## Part 2 – Building the CPU

## Exercise 1 – Next PC

### Task
<p align="center"><img src="Micro_architure/Lab_4_ques_nextPC.png" alt="Lab Next PC" width="450"></p>

**What we are doing**
- The PC is a **state**: reset it to `0` if the **previous** instruction was a reset (`>>1$reset`), otherwise add one instruction (`32'd4` bytes) to the previous PC.
- Branch support is added later (Exercise 11).

```tlv
// External reset
$reset = *reset;

// Next PC Logic
$pc[31:0] = >>1$reset ? 32'd0 :
            (>>1$pc + 32'd4);
```
<p align="center"><img src="Micro_architure/Lab_4_soln_nextPC.png" alt="Next PC output" width="450"></p>

**Output analysis**
- `>>1` reads the value from one cycle earlier, so the PC is a flip-flop feeding back into itself, the same pattern as the counter in Lab 3.
- RISC-V instructions are 4 bytes long, so after reset the waveform shows `@0$pc` going `0000_0000 → 0004 → 0008 → 000c → 0010 → 0014 → ...`, up by **4 every clock**. This is exactly what the slide asks us to check.
- The same screenshot also shows the instruction fetch signals (`@1$imem_rd_addr`, `@1$imem_rd_data`, `@1$imem_rd_en`) and the program words stored in `/imem[0]` to `/imem[5]` (for example `0000_0533`, `0005_0733`, `00a5_0613`).
- The diagram shows `|cpu` with `@0` (`$pc`, `$reset`), `@1` (the memory read signals) and `/imem[7:0]` holding `$instr`.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 2 – Instruction fetch

### Task – part 1
<p align="center"><img src="Micro_architure/lab_4_ques_fetch1.png" alt="Lab fetch part 1" width="450"></p>

**What we are doing**
- Add the instruction memory that contains the program (it is provided). Uncomment the two macro lines `m4+imem(@1)` and `m4+cpu_viz(@4)`, compile, and observe the log errors.

```tlv
|cpu
   m4+imem(@1)    // Args: (read stage)
   m4+cpu_viz(@4) // For visualisation, argument should be at least equal to the last stage of CPU logic
```
<p align="center"><img src="Micro_architure/Implementation.png" alt="Implementation with imem macro" width="450"></p>

<p align="center"><img src="Micro_architure/lab_4_soln_fetch1.png" alt="Fetch part 1 output" width="450"></p>

**Output analysis**
- In the first screenshot only `m4+imem(@1)` is uncommented. The `LOG` tab shows a red warning icon, because the memory inputs are not connected yet. The diagram already shows the memory: `/imem[7:0]` with `$instr` in `@1`, and the unconnected `$imem_rd_addr`, `$imem_rd_en` and `$imem_rd_data` signals in `|cpu`.
- In the second screenshot both `m4+imem(@1)` and `m4+cpu_viz(@4)` are uncommented. The waveform still shows only `clk` and `reset`, because nothing drives the memory yet. The warnings tell us what is still missing: the next part connects the memory.

### Task – part 2
<p align="center"><img src="Micro_architure/lab_4_ques_fetch2.png" alt="Lab fetch part 2" width="450"></p>

**What we are doing**
1. `imem` expects two inputs: `$imem_rd_en` (read enable) and `$imem_rd_addr[M4_IMEM_INDEX_CNT-1:0]` (read address). It gives one output: `$imem_rd_data[31:0]`.
2. Connect it so that `$instr[31:0]` is read from the address `$pc[M4_IMEM_INDEX_CNT+1:2]`, **enabled every cycle after reset**.
3. Check `$instr` in simulation.

```tlv
@1
   // Instruction Memory Read Enable
   $imem_rd_en = !$reset;

   // Instruction Memory Address
   $imem_rd_addr[M4_IMEM_INDEX_CNT-1:0] =
         $pc[M4_IMEM_INDEX_CNT+1:2];

@2
   // Capture instruction from Instruction Memory
   $instr[31:0] = $imem_rd_data[31:0];

   // Intentionally unused until Decode is implemented
   `BOGUS_USE($instr)
```
<p align="center"><img src="Micro_architure/lab_4_soln_fetch2.png" alt="Fetch part 2 output" width="450"></p>

**Output analysis**
- `$imem_rd_en = !$reset` turns the memory read on every cycle except during reset.
- The address uses `$pc[M4_IMEM_INDEX_CNT+1:2]`. Skipping the lowest two bits divides the PC by 4, because the PC counts **bytes** but the memory holds one **32-bit instruction per entry**.
- `$instr` is taken in stage `@2`, one stage after the memory read, as the diagram shows (`$instr` node in `@2` connected to `$imem_rd_data`).
- `` `BOGUS_USE($instr) `` quiets the "unused signal" warning until the decoder uses `$instr`.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 3 – Instruction type decode

### Task
<p align="center"><img src="Micro_architure/lab_4_ques_decode.png" alt="Lab instruction types decode" width="450"></p>

**What we are doing**
- Bits `$instr[6:2]` decide the instruction type: I, R, S, B, J or U. We read the type from the slide's table and write one `$is_*_instr` signal for each type.

```tlv
// Instruction Type Decode
$is_i_instr =
      ($instr[6:2] == 5'b00000) ||
      ($instr[6:2] == 5'b00001) ||
      ($instr[6:2] == 5'b00100) ||
      ($instr[6:2] == 5'b00110) ||
      ($instr[6:2] == 5'b11001) ||
      ($instr[6:2] == 5'b11100);

$is_r_instr =
      ($instr[6:2] == 5'b01011) ||
      ($instr[6:2] == 5'b01100) ||
      ($instr[6:2] == 5'b01110) ||
      ($instr[6:2] == 5'b10100);

$is_s_instr =
      ($instr[6:2] == 5'b01000) ||
      ($instr[6:2] == 5'b01001);

$is_b_instr = ($instr[6:2] == 5'b11000);

$is_j_instr = ($instr[6:2] == 5'b11011);

$is_u_instr =
      ($instr[6:2] == 5'b00101) ||
      ($instr[6:2] == 5'b01101);
```
`$is_i_instr` and the start of `$is_r_instr`, plus the `$is_j_instr` and `$is_u_instr` lines, are visible in the screenshots. The remaining `$is_r_instr`, `$is_s_instr` and `$is_b_instr` values are written from the slide's table.

<p align="center"><img src="Micro_architure/lab_4_ans_decode.png" alt="Instruction type decode output" width="450"></p>

**Output analysis**
- Each row of the slide's table is `instr[6:5]` and each column is `instr[4:2]`. For example, row `00` and column `000` is `5'b00000`, which is an **I-type** (a load).
- I-type has six matching codes, R-type four, S-type two, U-type two, and B-type and J-type one each. Codes shown as `-` in the table are unused.
- The slide also shows the shorter form with don't-care bits (`==? 5'b0000x`). We wrote the full compares instead, which gives the same result.
- In the diagram, the `@2` stage now contains the `$is_i_instr`, `$is_r_instr`, `$is_s_instr`, `$is_b_instr`, `$is_u_instr` and `$is_j_instr` nodes connected to `$instr`.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 4 – Instruction immediate decode

### Task
<p align="center"><img src="Micro_architure/lab4_ques_instruction%20_immediate_code.png" alt="Lab instruction immediate decode" width="450"></p>

**What we are doing**
- Build the 32-bit immediate `$imm[31:0]` from the instruction bits. The bit layout is different for each instruction type, so we use a chain of `? :` selected by the instruction type.

```tlv
// Instruction Immediate Decode
$imm[31:0] =
   $is_i_instr ? { {20{$instr[31]}}, $instr[31:20] } :
   $is_s_instr ? { {20{$instr[31]}}, $instr[31:25], $instr[11:7] } :
   $is_b_instr ? { {19{$instr[31]}}, $instr[31], $instr[7], $instr[30:25], $instr[11:8], 1'b0 } :
   $is_u_instr ? { $instr[31:12], 12'b0 } :
   $is_j_instr ? { {11{$instr[31]}}, $instr[31], $instr[19:12], $instr[20], $instr[30:21], 1'b0 } :
                 32'b0;
```
The I-type, U-type and the start of the S, B and J lines are visible in the screenshot below (the right side is cut off). The rest of the S, B and J lines are written from the slide's bit table, so compare them with your file.

<p align="center"><img src="Micro_architure/lab4_ans_instruction%20_immediate_code.png" alt="Instruction immediate decode output" width="450"></p>

**Output analysis**
- `{20{$instr[31]}}` repeats the sign bit 20 times. This is **sign extension**: a negative immediate stays negative in 32 bits.
- Every case is exactly 32 bits wide. For example, I-type is 20 + 12 = 32 and U-type is 20 + 12 = 32.
- B-type and J-type end with `1'b0` because branch and jump targets are always even.
- U-type puts `$instr[31:12]` in the upper 20 bits and fills the lower 12 bits with zeros.
- `32'b0` is the default for R-type, which has no immediate.
- `` `BOGUS_USE($is_r_instr) `` and `` `BOGUS_USE($imm) `` quiet the unused-signal warnings for now.
- The diagram shows `$imm` in `@2` collecting data from the instruction-type signals and `$instr`.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 5 – Instruction field decode

### Task
<p align="center"><img src="Micro_architure/lab4_ques_instruction_Decode.png" alt="Lab instruction decode - extract fields" width="450"></p>

**What we are doing**
- Cut the 32-bit instruction into its fields using the RISC-V instruction formats (R, I, S, B, U, J). The fields that exist in (almost) every format are at fixed bit positions.

```tlv
$funct7[6:0] = $instr[31:25];
$rs2[4:0]    = $instr[24:20];
$rs1[4:0]    = $instr[19:15];
$funct3[2:0] = $instr[14:12];
$rd[4:0]     = $instr[11:7];
$opcode[6:0] = $instr[6:0];
```
<p align="center"><img src="Micro_architure/lab4_ans_instruction_Decode.png" alt="Instruction field decode output" width="450"></p>

**Output analysis**
- This is **pure wiring**: each field is just a slice of `$instr`, so no logic gates are needed.
- The code is in the section "Instruction Field Decode", followed by a section "Avoid unused signal warnings" (the `BOGUS_USE` macro).
- In the diagram all these signals appear in stage `@2`, right after the instruction is read from `/imem` in `@1`.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 6 – Field decode with when-conditions

### Task
<p align="center"><img src="Micro_architure/lab4_ques_instruction_field_Decode.png" alt="Lab RISC-V instruction field decode with when conditions" width="450"></p>

**What we are doing**
- Not every instruction has an `rs2` field. In I, U and J types those bits belong to the immediate. So `$rs2` should only be extracted when it is **valid**.
- We create `$rs2_valid` and use it as a **when-condition** (`?$rs2_valid`), the same idea as `?$valid` in Lab 3.

```tlv
// RS2 Valid Decode
$rs2_valid = $is_r_instr || $is_s_instr || $is_b_instr;

// Conditional RS2 extraction
?$rs2_valid
   $rs2[4:0] = $instr[24:20];

$rs1[4:0]    = $instr[19:15];
$funct3[2:0] = $instr[14:12];
$rd[4:0]     = $instr[11:7];
$opcode[6:0] = $instr[6:0];
```
<p align="center"><img src="Micro_architure/lab4_ans_instruction_field_Decode.png" alt="Field decode with when condition output" width="450"></p>

**Output analysis**
- Only **R-type, S-type and B-type** instructions have a real `rs2`, so `$rs2_valid` is the OR of those three types.
- Inside `?$rs2_valid`, `$rs2` is only computed (and only shown in the waveform) when the instruction really has a second source register. This makes debugging easier and avoids using a meaningless value.
- The diagram now shows two new nodes in `@2`: `$rs2_valid` and `$rs2` (with `$rs2_valid` controlling `$rs2`).
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 7 – RV32I instruction decode

### Task
<p align="center"><img src="Micro_architure/lab4_ques_instruction__Decode.png" alt="Lab instruction decode - RV32I table" width="450"></p>

**What we are doing**
- Decode which instruction it is by comparing `{funct7[5], funct3, opcode}` with the pattern in the RV32I table. The slide asks us to complete the **circled instructions**: `BEQ, BNE, BLT, BGE, BLTU, BGEU`, `ADDI` and `ADD`.
- `==?` compares with don't-care (`x`) bits, so `funct7[5]` is ignored for the branches and `ADDI`.

```tlv
// RISC-V Instruction Decode
$dec_bits[10:0] = {$funct7[5], $funct3, $opcode};

// Branch Instruction Decode
$is_beq  = ($dec_bits ==? 11'bx_000_1100011);
$is_bne  = ($dec_bits ==? 11'bx_001_1100011);
$is_blt  = ($dec_bits ==? 11'bx_100_1100011);
$is_bge  = ($dec_bits ==? 11'bx_101_1100011);
$is_bltu = ($dec_bits ==? 11'bx_110_1100011);
$is_bgeu = ($dec_bits ==? 11'bx_111_1100011);

// Arithmetic Instruction Decode
$is_addi = ($dec_bits ==? 11'bx_000_0010011);
$is_add  = ($dec_bits ==? 11'b0_000_0110011);

// Avoid unused signal warnings
`BOGUS_USE($dec_bits)
`BOGUS_USE($is_beq $is_bne $is_blt $is_bge $is_bltu $is_bgeu $is_addi $is_add)
```
<p align="center"><img src="Micro_architure/lab4_ans_instruction__Decode.png" alt="RV32I instruction decode output" width="450"></p>

**Output analysis**
- All six branches share the opcode `1100011` and differ only in `funct3`.
- `ADDI` has opcode `0010011` and `funct3 = 000`. `ADD` has opcode `0110011`, `funct3 = 000` and `funct7[5] = 0` (`SUB` is the same with `funct7[5] = 1`), so ADD needs `funct7[5]` in the pattern.
- Until all instructions are decoded, the unused `$is_*` signals are silenced with the `` `BOGUS_USE($is_beq $is_bne ...) `` macro (no commas between the names).
- The diagram now shows `$dec_bits` and the new nodes `$is_beq`, `$is_bne`, `$is_blt`, `$is_bge`, `$is_bltu`, `$is_bgeu`, `$is_addi` and `$is_add` in stage `@2`.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 8 – Register file read

### Task
<p align="center"><img src="Micro_architure/lab4_ques_Registerfile.png" alt="Lab register file read" width="450"></p>

**What we are doing**
- Uncomment the register-file macro `m4+rf(@1, @1)` and connect its read ports: read `$rs1` and `$rs2` when they are valid. The default values for the other inputs are given.
- On reset every register is set to its own index (for example `x5 = 32'd5`), so there are meaningful values to see in simulation.

```tlv
// Register File Read
$rf_rd_en1 = $rs1_valid;
$rf_rd_index1[4:0] = $rs1[4:0];

$rf_rd_en2 = $rs2_valid;
$rf_rd_index2[4:0] = $rs2[4:0];
```
`$rs1_valid` is made in the same way as `$rs2_valid`, for the instruction types that have an `rs1` field.

<p align="center"><img src="Micro_architure/lab4_ans_Registerfile.png" alt="Register file read output" width="450"></p>

**Output analysis**
- The register file is a **2-read, 1-write** block. Each read port has an enable (`$rf_rd_en1/2`), an index (`$rf_rd_index1/2`) and returns data (`$rf_rd_data1/2`).
- The read enables are driven by `$rs1_valid` and `$rs2_valid`, so a register is only read when the instruction really uses it.
- The diagram now has a `/xreg[31:0]` block (the 32 registers, the array from Part 1) next to `|cpu`, with the read signals `$rf_rd_en*`, `$rf_rd_index*` and the read data coming out in stage `@3`.
- `TLV Exit Code: 0`. The screenshot shows the compile finished (the log is cut at "Simulating and tracing...").

---

## Exercise 9 – ALU

### Task
<p align="center"><img src="Micro_architure/lab4_ques_ALU.png" alt="Lab ALU" width="450"></p>

**What we are doing**
- Assign the ALU `$result` for **ADD** and **ADDI**. (Other instructions are filled in later.)
- ADDI adds the first source register and the immediate. ADD adds the two source registers. Everything else gives `32'bx` (don't care).

```tlv
@4
   //=============================
   // ALU - ADD and ADDI
   //=============================

   $result[31:0] =
        (>>2$is_addi) ? ((>>1$rf_rd_data1) + (>>2$imm)) :
        (>>2$is_add)  ? ((>>1$rf_rd_data1) + (>>1$rf_rd_data2)) :
                         32'bx;

   `BOGUS_USE($result)
```
<p align="center"><img src="Micro_architure/lab4_ans_ALU.png" alt="ALU output" width="450"></p>

**Output analysis**
- The slide shows the ALU in one stage with `$src1_value` and `$src2_value`. In our pipelined version the ALU is in stage `@4`, so every input from an earlier stage is read with `>>N`, where N is the number of stages back:
  - `$is_addi`, `$is_add` and `$imm` are made in the decode stage `@2`, so they are used as `>>2$...`.
  - `$rf_rd_data1/2` come from the register file read in `@3`, so they are used as `>>1$...`.
- The expression is a `? :` chain: `ADDI` first, then `ADD`, otherwise `32'bx`.
- `` `BOGUS_USE($result) `` keeps the tool quiet until the result is used by the register file write in the next exercise.
- The diagram shows the whole CPU: stages `@0` to `@6`, with `/imem[7:0]` on the left and `/xreg[31:0]` on the right. The log in this screenshot is cut at "Simulating and tracing...". The next exercise's screenshot shows the full pass.

---

## Exercise 10 – Register file write

### Task
<p align="center"><img src="Micro_architure/lab4_ques_register_file_write.png" alt="Lab register file write" width="450"></p>

**What we are doing**
1. Write `$result` into register `$rd` when `$rd_valid` (a valid instruction).
2. Debug in simulation: registers should be both written and read.
3. In RISC-V, **`x0` is always zero**, so writes to it must be ignored. Disable the write if `$rd` is 0.

```tlv
//=============================
// REGISTER FILE WRITE
//=============================

$rf_wr_en = (>>2$rd_valid) && (>>2$rd != 5'd0);

$rf_wr_index[4:0] = >>2$rd;

$rf_wr_data[31:0] = $result;
```
<p align="center"><img src="Micro_architure/lab4_ans_register_file_write.png" alt="Register file write output" width="450"></p>

**Output analysis**
- **x0 rule:** `$rf_wr_en = (>>2$rd_valid) && (>>2$rd != 5'd0)`. The write is enabled only for a valid instruction **and** only if the destination is not `x0`, so `x0` stays zero.
- `$rd` and `$rd_valid` are made in the decode stage `@2`, while the write happens in `@4`, so they are read with `>>2`.
- The write port gets the destination `$rf_wr_index = >>2$rd` and the data `$rf_wr_data = $result`. This closes the loop: the register file is read in `@3`, the ALU computes in `@4`, and the result is written back.
- The diagram shows `|cpu` with `/imem[7:0]`, the `/xreg[31:0]` register file at the top right, and the feedback from the ALU result to the register file.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 11 – Branches

### Task
<p align="center"><img src="Micro_architure/lab4_ques_branch1.png" alt="Lab branches - taken branch" width="450"></p>

<p align="center"><img src="Micro_architure/lab4_ques_branch2.png" alt="Lab branches - branch target and PC" width="450"></p>

**What we are doing**
1. Write `$taken_br` as a ternary chain based on `$is_bxx`, defaulting to `1'b0`.
2. Compute the branch target `$br_tgt_pc = $pc + $imm`.
3. Change the `$pc` MUX so that it uses the **previous** `$br_tgt_pc` when the **previous** instruction was a taken branch.
4. Check in simulation: the program should now **sum the values 1 to 9**.

```tlv
//=============================
// BRANCH CONDITION
//=============================

$taken_br =
     (>>2$is_beq)  ? (>>1$rf_rd_data1 == >>1$rf_rd_data2) :
     (>>2$is_bne)  ? (>>1$rf_rd_data1 != >>1$rf_rd_data2) :
     (>>2$is_blt)  ? (( >>1$rf_rd_data1 < >>1$rf_rd_data2) ^
                      (>>1$rf_rd_data1[31] != >>1$rf_rd_data2[31])) :
     (>>2$is_bge)  ? (( >>1$rf_rd_data1 >= >>1$rf_rd_data2) ^
                      (>>1$rf_rd_data1[31] != >>1$rf_rd_data2[31])) :
     (>>2$is_bltu) ? (>>1$rf_rd_data1 < >>1$rf_rd_data2) :
     (>>2$is_bgeu) ? (>>1$rf_rd_data1 >= >>1$rf_rd_data2) :
                     1'b0;

//=============================
// BRANCH TARGET PC
//=============================

$br_tgt_pc[31:0] = (>>2$pc) + (>>2$imm);
```
The right side of the `$taken_br` lines is cut off in the screenshot, so check the compare operands against your file. The change that feeds `$br_tgt_pc` back into the `$pc` MUX is below the visible part of the screenshot. Following the slide, the `$pc` MUX uses the previous `$br_tgt_pc` when the previous instruction was a taken branch.

<p align="center"><img src="Micro_architure/lab4_ans_branch.png" alt="Branch output" width="450"></p>

**Output analysis**
- The comparison rules come from the slide:

| Instruction | Condition |
|-------------|-----------|
| BEQ | `==` |
| BNE | `!=` |
| BLT | `(x1 < x2) ^ (x1[31] != x2[31])` |
| BGE | `(x1 >= x2) ^ (x1[31] != x2[31])` |
| BLTU | `<` (unsigned) |
| BGEU | `>=` (unsigned) |

- Signed compares (BLT, BGE) use the unsigned `<` / `>=` and then **flip the result when the two sign bits differ**, because a negative number looks like a huge unsigned number.
- Branches are only taken when the instruction is a branch, so the default is `1'b0` (not taken).
- As in the ALU, the register data comes from `@3` (`>>1`) and the decode signals from `@2` (`>>2`).
- The branch target is `PC + imm`, where `$imm` is the B-type immediate from Exercise 4.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 12 – Testbench

### Task
<p align="center"><img src="Micro_architure/Lab_4_ques_testbench.png" alt="Lab testbench" width="450"></p>

**What we are doing**
- Tell Makerchip when the simulation passes by watching register `x10`, which holds the sum of the program.

```tlv
// Testbench: passes when x10 holds 1+2+...+9
*passed = |cpu/xreg[10]>>5$value == (1+2+3+4+5+6+7+8+9);
*failed = 1'b0;

|cpu
   m4+imem(@1)
   m4+rf(@1, @1)

m4+cpu_viz(@4)
```
<p align="center"><img src="Micro_architure/lab_4_soln_testbench.png" alt="Testbench output with VIZ" width="450"></p>

**Output analysis**
- `|cpu/xreg[10]>>5$value` is the value stored in register `x10`, looked at 5 cycles back, so that it lines up with the pipeline delay between an instruction being fetched and its result reaching the register file.
- The test passes when `x10` equals `1+2+...+9 = 45`. This replaces the old "pass after 40 cycles" rule.
- The VIZ window on the right shows the program the CPU runs:

| Instruction | Meaning |
|-------------|---------|
| `ADD r10, r0, r0` | `r10 = 0` |
| `ADD r14, r10, r0` | `r14 = 0` (running sum) |
| `ADDI r12, r10, 10` | `r12 = 10` (loop limit) |
| `ADD r13, r10, r0` | `r13 = 0` (counter) |
| `ADD r14, r13, r14` | `r14 = r14 + r13` |
| `ADDI r13, r13, 1` | `r13 = r13 + 1` |
| `BLT r13, r12, -8` | if `r13 < r12`, jump back 2 instructions (to the `ADD r14, r13, r14` line) |
| `ADD r10, r14, r0` | `r10 = r14` (result) |

- The loop adds `0 + 1 + ... + 9` into `r14`, then the last instruction copies it into `r10`.
- The register file panel in the VIZ shows `10: 45` highlighted, and `r14 = 45`, `r12 = 10`, `r13 = 10`. All other registers still hold their own index from reset (`1: 1`, `2: 2`, ...). The arrow `->` marks the last `ADD r10, r14, r0` instruction, shown at cycle 38.
- The branch code in this final screenshot is written with the slide's names (`$src1_value`, `$src2_value`, `$br_tgt_pc = $pc + $imm`), the same logic as Exercise 11.

---

## Final result

<p align="center"><img src="Micro_architure/final%20_result.png" alt="Final RISC-V CPU diagram" width="450"></p>

This is the diagram of the finished CPU in Makerchip:
- `@0` holds the `$pc` and `$reset`.
- `@1` reads `/imem[7:0]` (the program).
- `@2` holds all the decode signals (`$is_*_instr`, `$imm`, `$rs1`, `$rs2`, `$rd`, `$funct3`, `$opcode`, `$dec_bits`, ...).
- `@3` reads the registers, `@4` does the ALU and branch work, and `@5` / `@6` write the result into `/xreg[31:0]`.
- The many purple wires are the `>>N` connections that carry values between stages.

---

## Summary of learning

- A CPU is a loop: **fetch → decode → read registers → execute → write back**, with the PC choosing the next instruction.
- The PC is a state signal: `>>1$pc + 4` normally, `0` on reset, and the branch target when a branch is taken.
- The instruction memory is read with the word address `$pc[M4_IMEM_INDEX_CNT+1:2]`, because the PC counts bytes and each instruction is 4 bytes.
- Decode is mostly wiring and comparisons: instruction type from `$instr[6:2]`, fields from fixed bit positions, and the instruction from `{funct7[5], funct3, opcode}`.
- **Sign extension** (`{20{$instr[31]}}`) keeps negative immediates correct in 32 bits.
- When-conditions such as `?$rs2_valid` compute a field only when it exists.
- The register file is a 2-read, 1-write array, and **x0 must stay zero**, so writes to it are disabled.
- In a pipeline, values from earlier stages are used with `>>N` (for example `>>2$imm`, `>>1$rf_rd_data1`).
- Signed branch compares (BLT, BGE) need the extra sign-bit check, while BLTU and BGEU are plain unsigned compares.
- A testbench can watch a register (`x10`) so the simulation passes only when the program gives the right answer (`45`).

## How to run

1. Open [makerchip.com](https://makerchip.com) and load the RISC-V course template ("Default Template" for the CPU lab).
2. Paste the code of an exercise inside the `|cpu` pipeline in the right stage (`@0`, `@1`, `@2`, ...), keeping 3-space indentation and no tabs.
3. Click **E → Compile**.
4. Check the **Diagram**, **Waveform**, **VIZ** and **Log** (`Simulation PASSED!!!`).

*Course material: Redwood EDA.*
