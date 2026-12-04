# Lab 5 – Pipelined RISC-V CPU in TL-Verilog (Makerchip)

Hands-on lab from the **Redwood EDA / Makerchip** course. In Lab 4 the RISC-V core handled one instruction at a time. In Lab 5 we turn it into a **pipelined CPU**: instructions overlap in time, invalid instructions are cleared after branches, the register file gets a **bypass**, the ALU is completed, and **loads, stores and jumps** are added. At the end, the full working CPU code is included.

**Tool:** [Makerchip IDE](https://makerchip.com) (browser based, no install)
**Language:** TL-Verilog (with the course `m4` macros such as `m4+imem(...)`, `m4+rf(...)`, `m4+dmem(...)`)
**Result:** The CPU runs the "sum 1 to 9" program, stores the result to memory with `SW`, loads it back into `x15` with `LW`, and finishes with `Simulation PASSED!!!`.

---

## Repository structure

This README, the final code file and all screenshots are in the same folder, `LAB5/Pipeling`:

```
RISCV/
└── LAB5/
    └── Pipeling/
        ├── README.md
        ├── final_output_code.v   # final working CPU code (see the last section)
        └── ...png                # question slides (lab5_ques_...) and my Makerchip answers (lab5_soln_..., lab5_ans_...)
```

---

## Part 1 – Theory

### Waterfall logic diagram

<p align="center"><img src="waterfall_logic.png" alt="Waterfall logic diagram" width="450"></p>

Each instruction runs through its **own copy of the pipeline**, and the next instruction starts a little later, like a waterfall. Values that one instruction needs from the instruction before it (the next PC, or a register written by the previous instruction) travel along **`>>N` wires** from one pipeline copy to the next. This is how TL-Verilog expresses dependencies between instructions: `>>1` means "from the previous instruction's pipeline", `>>2` "from two instructions ago", and so on.

### RISC-V waterfall diagram and hazards

<p align="center"><img src="diagram%20_waterfall_hazard.png" alt="Waterfall diagram and hazards" width="450"></p>

The slide shows the pipeline steps **P** (next PC), **D** (fetch/decode), **R** (register read), **E** (ALU execute) and **W** (register write), and a small loop: `add a4,a3,a4`, `addi a3,a3,1`, `blt a3,a2,loop`. A new instruction starts every cycle, which creates two kinds of **hazards**:

- **Data hazard (red arrows):** `addi` writes `a3` only in its `W` step, but the next instruction `blt` already needs `a3` in its `R` step. The value is read before it is written, so `blt` would see the old `a3`.
- **Control hazard (blue arrow):** `blt` only knows whether it jumps back to `loop` in its `E` step. By then the next instructions have already started. The new target is also needed earlier (in `P`) than it is available.

<p align="center"><img src="diagram_waterfall_hazard2.png" alt="Waterfall diagram with invalid cycles" width="450"></p>

The fix on the next slide is to **space the instructions out**: only every third instruction is valid and the two rows in between (grey) are **invalid** (empty). Now every red and blue arrow goes **forward in time**, so the data is ready when the next valid instruction needs it. This is exactly the "3-cycle `$valid`" idea of Exercise 1.

### Branches in the waterfall

<p align="center"><img src="lab5_branch.png" alt="Branches in the waterfall diagram" width="450"></p>

When a branch (`blt`) is taken, the next two instructions (`add a0,a4,zero` and `ret`, grey with blue `x` marks) were fetched from the wrong path, so they are **cancelled** (invalid). The next valid instruction is the branch target (`loop: add a4,a3,a4`). This is the branch "shadow" built in Exercise 5.

### Loads and the pipeline

<p align="center"><img src="lab5_load_stores2.png" alt="Loads in the pipeline" width="450"></p>

The slide shows the five pipeline steps: **P** (PC), **D** (decode), **R** (register read), **E** (execute) and **W** (write). Each new instruction starts one cycle after the previous one.

- A **load** (`load a2, a4, offset`) gets its data from memory late, so the data cannot be written back in the normal slot.
- The two instructions right after the load (`add a0, a4, zero` and `ret`, shown grey with blue `x` marks) are **cancelled** (they become invalid). They are fetched again after the load (the green `add` and `ret` below them). This is called a **load redirect**.
- The blue arrow shows the load data being written **two instructions later**.

### Loads and stores

<p align="center"><img src="lab5_load_stores1.png" alt="Loads and stores" width="450"></p>

- **Load** (`LW, LH, LB, LHU, LBU`): `LOAD rd, imm(rs1)` reads memory: `rd <= DMem[addr]`.
- **Store** (`SW, SH, SB`): `STORE rs2, imm(rs1)` writes memory: `DMem[addr] <= rs2`.
- The address is `addr <= rs1 + imm`, **the same add as `addi`**. So the ALU can compute the address.
- The diagram shows the load/store address and the store data going to `DMem Rd/Wr` in stage `@4`, and the load data `$ld_data[31:0]` coming out in stage `@5`.
- The bars on the right show the three access sizes: word (32 bits), half (16 bits) and byte (8 bits).

### Jumps

<p align="center"><img src="lab5_jump.png" alt="Jumps" width="450"></p>

- **JAL:** jump to `PC + IMM`. This is an unconditional branch, so it reuses the branch target `$br_tgt_pc`.
- **JALR:** jump to `SRC1 + IMM` (a register plus an immediate), so it needs its own target adder.

---

## Part 2 – Building the pipelined CPU

## Exercise 1 – 3-cycle `$valid` and PC mux

### Task
<p align="center"><img src="Lab5_ques_3cycleinvalid.png" alt="Lab 3-cycle valid question" width="450"></p>

**What we are doing**
1. Create `$start` to give the first `$valid` pulse (reset was active last cycle, but not this cycle).
2. Create `$valid`: `0` during `$reset`, `1` for `$start`, otherwise `>>3$valid`. Check the simulation.

The result is a `$valid` signal that is high **once every 3 cycles**: each instruction gets 3 cycles to finish.

```tlv
|cpu
   @0
      $reset = *reset;

      // Lab 1: 3-cycle $valid
      $start = !$reset && >>1$reset;
      $valid = $reset ? 1'b0 :
               $start ? 1'b1 :
                        >>3$valid;

      // Lab 2: PC mux (values from 3 cycles ago)
      $pc[31:0] = >>1$reset ? 32'd0 :
                  >>3$valid_taken_br ? >>3$br_tgt_pc :
                                       >>3$inc_pc;

   @1
      $inc_pc[31:0] = $pc + 32'd4;
```
<p align="center"><img src="Lab5_soln_3cycleinvalid.png" alt="3-cycle valid output" width="450"></p>

**Output analysis**
- `$start = !$reset && >>1$reset` is high for exactly **one cycle**: the first cycle where reset is low but was high in the previous cycle.
- After that, `>>3$valid` repeats the pulse every 3 cycles, so `$valid` is `1, 0, 0, 1, 0, 0, ...` (the waveform on the slide shows the same pattern after reset).
- The PC mux now reads values from **3 cycles ago** (`>>3$inc_pc`, `>>3$br_tgt_pc`, `>>3$valid_taken_br`), because the previous instruction is 3 cycles old.
- In the diagram `|cpu` has stage `@0` (`$pc`, `$reset`, `$start`, `$valid`), a large `@1` stage with the decode logic, small `@2` and `@3` stages, `/imem[7:0]` and the `/xreg[31:0]` register file.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 2 – 3-cycle RISC-V (part 1): valid instructions only

### Task
<p align="center"><img src="lab5_ques_cycleRISCV1.png" alt="Lab 3-cycle RISC-V part 1" width="450"></p>

**What we are doing**
1. Avoid writing the register file for **invalid** instructions.
2. Avoid redirecting the PC for invalid (branch) instructions. Introduce `$valid_taken_br = $valid && $taken_br;` and use it in the PC mux.
3. Update the inter-instruction dependency alignments (`>>3`).
4. Debug until passing.

```tlv
//=============================
// Register file write: only for VALID instructions
//=============================
$rf_wr_en = $valid && $rd_valid && ($rd != 5'd0);
$rf_wr_index[4:0] = $rd;
$rf_wr_data[31:0] = $result;

//=============================
// Branches
//=============================
$taken_br =
     $is_beq  ? ($src1_value == $src2_value) :
     $is_bne  ? ($src1_value != $src2_value) :
     $is_blt  ? (($src1_value < $src2_value)  ^ ($src1_value[31] != $src2_value[31])) :
     $is_bge  ? (($src1_value >= $src2_value) ^ ($src1_value[31] != $src2_value[31])) :
     $is_bltu ? ($src1_value < $src2_value) :
     $is_bgeu ? ($src1_value >= $src2_value) :
                1'b0;

// Only VALID branches may redirect the PC
$valid_taken_br = $valid && $taken_br;
```
The right side of the BLT and BGE lines is cut off in the screenshot, so they are written from the slide's rules.

<p align="center"><img src="lab5_soln_cycleRISCV2.png" alt="Valid taken branch output" width="450"></p>

**Output analysis**
- Because only one instruction in 3 cycles is valid, the other two cycles carry **garbage**. Gating the register write with `$valid` (`$rf_wr_en = $valid && $rd_valid && ($rd != 5'd0)`) makes sure only valid instructions change the registers. The `$rd != 5'd0` part keeps `x0` at zero.
- `$valid_taken_br = $valid && $taken_br` makes sure an invalid instruction can never redirect the PC, even if its junk data happens to look like a taken branch.
- The `$taken_br` chain is the same as in Lab 4, with defaults `1'b0`.
- The ALU default is now `32'b0` instead of `32'bx`.
- `BOGUS_USE(...)` still silences the warnings for signals that are not used yet.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 3 – 3-cycle RISC-V (part 2): partition into stages

### Task
<p align="center"><img src="lab5_ques_cycleRISCV2.png" alt="Lab 3-cycle RISC-V part 2" width="450"></p>

**What we are doing**
1. Partition the logic into pipeline stages as shown on the slide (the red lines). Add stages and cut-and-paste the code.
2. For the register file use `m4+rf(@2, @3)`, which implies `>>2`. Since the previous two instructions do not update the register file, `>>1`, `>>2` and `>>3` are functionally equivalent.
3. Debug as needed.

The slide notes: *"You just changed most of your RTL code and added many lines!"*

```tlv
@2
   // Branch target adder sits in this stage on the slide
   $br_tgt_pc[31:0] = $pc + $imm;

@3
   $src1_value[31:0] = $rf_rd_data1;
   $src2_value[31:0] = $rf_rd_data2;

   //=============================
   // ALU
   //=============================
   $result[31:0] =
        $is_addi ? ($src1_value + $imm) :
        $is_add  ? ($src1_value + $src2_value) :
                    32'b0;

   //=============================
   // Register file write: only for VALID instructions
   //=============================
   $rf_wr_en = $valid && $rd_valid && ($rd != 5'd0);
   $rf_wr_index[4:0] = $rd;
   $rf_wr_data[31:0] = $result;

   //=============================
   // Branches
   //=============================
   $taken_br = ...
```
<p align="center"><img src="lab5_soln_registerfilebypass2.png" alt="Partitioned stages output" width="450"></p>

**Output analysis**
- The branch target `PC + imm` is computed in stage `@2`, the register values, the ALU, the register-file write and the branch condition are in stage `@3`, matching the red stage lines on the slide.
- **Retiming does not change behaviour.** The logic is the same as before, only its stage numbers changed. Any signal used in a different stage gets a `>>N` (or the stage is added for you).
- The diagram is now much bigger: stage blocks `@0` to `@3`, `/imem[7:0]` and `/xreg[31:0]`, and many more wires between stages.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 4 – Register file bypass

### Theory
<p align="center"><img src="lab5_ques_registerfilebypass.png" alt="Register file bypass theory" width="450"></p>

The slide shows three instructions overlapping. A register is written late in the pipeline (`RF Wr`), but the next instruction needs it early (`RF Rd`). The **red dashed line** shows that the value would arrive too late. The **blue path** is the **bypass**: a MUX in front of the ALU takes the previous instruction's ALU result directly, instead of waiting for it to pass through the register file.

### Task
<p align="center"><img src="lab5_ques_registerfilebypass2.png" alt="Lab register file bypass" width="450"></p>

**What we are doing**
1. The register file read uses the register file as it was written **2 instructions ago** (instead of 3).
2. Update the expressions for `$srcX_value` to select the **previous `$result`** when it was written to the register file (write enable) **and** the previous `$rd` equals `$rsX`.
3. This should have no effect yet.

```tlv
// Register file bypass
$src1_value[31:0] =
     (>>1$rf_wr_en && (>>1$rf_wr_index == $rf_rd_index1)) ? >>1$result :
                                                            $rf_rd_data1;
$src2_value[31:0] =
     (>>1$rf_wr_en && (>>1$rf_wr_index == $rf_rd_index2)) ? >>1$result :
                                                            $rf_rd_data2;
```
<p align="center"><img src="lab5_soln_completeALUcode.png" alt="Register file bypass output" width="450"></p>

**Output analysis**
- `>>1$rf_wr_en` tells us the previous instruction really wrote a register, and `>>1$rf_wr_index == $rf_rd_index1` tells us it wrote **the register we are reading now**. If both are true, we use `>>1$result` (the fresh value) instead of the old register file data.
- Otherwise the normal `$rf_rd_data1/2` is used.
- This has **no visible effect yet** because instructions are still issued 3 cycles apart. It becomes important in the next exercise, when a new instruction starts every cycle.
- The same screenshot also shows the `@3 $valid` line and the intermediate ALU results (Exercises 5 and 7). Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 5 – Branches with a 3-cycle penalty

### Task
<p align="center"><img src="lab5_ques_branch.png" alt="Lab branches" width="450"></p>

**What we are doing**
1. Replace the `@1 $valid` assignment with a `@3 $valid` assignment based on the **non-existence of a valid `$taken_br` in the previous two instructions**.
2. **Increment the PC every cycle** (not every 3 cycles).
3. The PC redirect for branches is already 3 cycles, so no change there.
4. Debug and save.

```tlv
@2
   $br_tgt_pc[31:0] = $pc + $imm;

@3
   //=============================
   // Step 1: $valid now lives in @3.
   // Invalid if reset, or if either of the previous 2 instructions
   // was a valid taken branch (we fetched down the wrong path)
   //=============================
   $valid = !$reset && !(>>1$valid_taken_br || >>2$valid_taken_br);
```
The right end of the `$valid` line is cut off in the screenshot (it continues with `>>2$valid_taken_br`).

<p align="center"><img src="lab5_ans_branch.png" alt="Branch valid output" width="450"></p>

**Output analysis**
- Now a new instruction enters the pipeline **every cycle**. A taken branch is only known in stage `@3`, so the **two instructions already fetched after it** are on the wrong path. They are marked invalid.
- `!(>>1$valid_taken_br || >>2$valid_taken_br)` says: "I am valid only if neither of the previous two instructions was a valid taken branch." This is the **2-cycle shadow** of a branch, the waterfall idea from Part 1.
- `!$reset` keeps everything invalid during reset.
- Using `$valid_taken_br` (not `$taken_br`) means an invalid instruction in the shadow cannot start another shadow.
- This is where the register-file bypass from Exercise 4 starts to matter, because back-to-back instructions now overlap.
- In the screenshot, the `@3` stage holds the `$valid` line, followed by the register file bypass and the start of the ALU (`$is_addi ? ($src1_value + $imm)`). The diagram shows `/imem[7:0]` and `/xreg[31:0]` around the large `|cpu` pipeline.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 6 – Complete instruction decode

### Task
<p align="center"><img src="lab_5_ques_instructionDecode.png" alt="Lab complete instruction decode" width="450"></p>

**What we are doing**
1. Complete the remaining instructions of the RV32I table (except FENCE, ECALL, EBREAK), **except loads**. This uses the same `$dec_bits` compare as in Lab 4.
2. All **loads are treated the same**, so `$is_load` is generated from the **opcode only**.
3. Confirm save.

```tlv
$dec_bits[10:0] = {$funct7[5], $funct3, $opcode};

// U-type and jumps
$is_lui   = ($dec_bits ==? 11'bx_xxx_0110111);
$is_auipc = ($dec_bits ==? 11'bx_xxx_0010111);
$is_jal   = ($dec_bits ==? 11'bx_xxx_1101111);
$is_jalr  = ($dec_bits ==? 11'bx_000_1100111);

// Branches
$is_beq  = ($dec_bits ==? 11'bx_000_1100011);
$is_bne  = ($dec_bits ==? 11'bx_001_1100011);
$is_blt  = ($dec_bits ==? 11'bx_100_1100011);
$is_bge  = ($dec_bits ==? 11'bx_101_1100011);
$is_bltu = ($dec_bits ==? 11'bx_110_1100011);
$is_bgeu = ($dec_bits ==? 11'bx_111_1100011);

// Loads: all treated the same, so decode from opcode only
$is_load = ($opcode == 7'b0000011);

// Stores
$is_sb = ($dec_bits ==? 11'bx_000_0100011);
$is_sh = ($dec_bits ==? 11'bx_001_0100011);
$is_sw = ($dec_bits ==? 11'bx_010_0100011);

// Immediate ALU ops
$is_addi  = ($dec_bits ==? 11'bx_000_0010011);
$is_slti  = ($dec_bits ==? 11'bx_010_0010011);
$is_sltiu = ($dec_bits ==? 11'bx_011_0010011);
$is_xori  = ($dec_bits ==? 11'bx_100_0010011);
$is_ori   = ($dec_bits ==? 11'bx_110_0010011);
$is_andi  = ($dec_bits ==? 11'bx_111_0010011);
$is_slli  = ($dec_bits ==? 11'b0_001_0010011);
$is_srli  = ($dec_bits ==? 11'b0_101_0010011);
$is_srai  = ($dec_bits ==? 11'b1_101_0010011);

// Register-register ALU ops
$is_add  = ($dec_bits ==? 11'b0_000_0110011);
$is_sub  = ($dec_bits ==? 11'b1_000_0110011);
$is_sll  = ($dec_bits ==? 11'b0_001_0110011);
$is_slt  = ($dec_bits ==? 11'b0_010_0110011);
$is_sltu = ($dec_bits ==? 11'b0_011_0110011);
$is_xor  = ($dec_bits ==? 11'b0_100_0110011);
$is_srl  = ($dec_bits ==? 11'b0_101_0110011);
$is_sra  = ($dec_bits ==? 11'b1_101_0110011);
$is_or   = ($dec_bits ==? 11'b0_110_0110011);
$is_and  = ($dec_bits ==? 11'b0_111_0110011);
```
The U-type, jump, branch, load and store lines and the first immediate ALU lines (`$is_addi`, `$is_slti`) are visible in the screenshot below. The rest of the immediate and register-register lines are written from the RV32I table on the slide, so compare them with your file.

<p align="center"><img src="lab_5_ans_instructionDecode.png" alt="Complete instruction decode output" width="450"></p>

**Output analysis**
- `LUI`, `AUIPC` and `JAL` are identified by the **opcode alone**, so `funct3` and `funct7[5]` are don't-care (`x_xxx`). `JALR` also needs `funct3 = 000`.
- All five load types (`LB, LH, LW, LBU, LHU`) share the opcode `0000011`, so one signal is enough: `$is_load = ($opcode == 7'b0000011)`. The load size does not matter for this lab, because the lab treats all loads the same.
- The stores are told apart by `funct3`: `SB = 000`, `SH = 001`, `SW = 010`.
- `funct7[5]` is needed only to tell apart pairs of instructions with the same opcode and `funct3`: `ADD`/`SUB` and `SRL`/`SRA` (and `SRLI`/`SRAI`).
- The VIZ window in the screenshot shows the sum program running (at cycle 57), and the log shows `TLV Exit Code: 0`.

---

## Exercise 7 – Complete ALU

### Task
<p align="center"><img src="lab5_ques_completeALUcode.png" alt="Lab complete ALU" width="450"></p>

**What we are doing**
- Assign `$result` for all the other instructions. Some of them (`SLTU`, `SLTIU`, `SRA`, `SRAI`, `SLT`, `SLTI`) need **intermediate result signals** (the blue box on the slide).

```tlv
//=============================
// Intermediate results (the blue box on the slide)
//=============================
// Unsigned less-than (0 or 1)
$sltu_rslt[31:0]  = {31'b0, $src1_value < $src2_value};
$sltiu_rslt[31:0] = {31'b0, $src1_value < $imm};

// Sign-extended src1 for arithmetic right shifts
$sext_src1[63:0] = { {32{$src1_value[31]}}, $src1_value };
$sra_rslt[63:0]  = $sext_src1 >> $src2_value[4:0];
$srai_rslt[63:0] = $sext_src1 >> $imm[4:0];

//=============================
// Complete ALU
//=============================
$result[31:0] =
     $is_andi  ? $src1_value & $imm :
     $is_ori   ? $src1_value | $imm :
     $is_xori  ? $src1_value ^ $imm :
     $is_addi  ? $src1_value + $imm :
     $is_slli  ? $src1_value << $imm[5:0] :
     $is_srli  ? $src1_value >> $imm[5:0] :
     $is_and   ? $src1_value & $src2_value :
     $is_or    ? $src1_value | $src2_value :
     $is_xor   ? $src1_value ^ $src2_value :
     $is_add   ? $src1_value + $src2_value :
     $is_sub   ? $src1_value - $src2_value :
     $is_sll   ? $src1_value << $src2_value[4:0] :
     $is_srl   ? $src1_value >> $src2_value[4:0] :
     $is_sltu  ? $sltu_rslt :
     $is_sltiu ? $sltiu_rslt :
     $is_lui   ? {$imm[31:12], 12'b0} :
     $is_auipc ? $pc + $imm :
     $is_jal   ? $pc + 32'd4 :
     $is_jalr  ? $pc + 32'd4 :
     $is_srai  ? $srai_rslt[31:0] :
     $is_slt   ? (($src1_value[31] == $src2_value[31]) ? $sltu_rslt :
                                                         {31'b0, $src1_value[31]}) :
     $is_slti  ? (($src1_value[31] == $imm[31]) ? $sltiu_rslt :
                                                  {31'b0, $src1_value[31]}) :
     $is_sra   ? $sra_rslt[31:0] :
                 32'b0;
```
The intermediate-result lines are visible in the screenshot below. The `$result` chain is written from the slide's table, so compare it with your file. The decode signals for these instructions (for example `$is_sub`, `$is_sll`, `$is_slt`, `$is_sltu`, `$is_xor`, `$is_srl`, `$is_sra`, `$is_or`, `$is_and`) are made as in Exercise 6, from `{$funct7[5], $funct3, $opcode}`.

<p align="center"><img src="lab5_soln_completeALUcode.png" alt="Complete ALU output" width="450"></p>

**Output analysis**
- **Shifts:** `SLL`/`SRL` use only the low 5 bits of `$src2_value`, and the immediate forms use `$imm[5:0]` (as on the slide).
- **Compare (unsigned):** `SLTU` and `SLTIU` give `1` or `0`, stored in a 32-bit value `{31'b0, ...}`.
- **Compare (signed):** `SLT` and `SLTI` use the unsigned result when the two sign bits are equal. When the signs differ, the answer is just the sign bit of `src1` (`1` if `src1` is negative).
- **Arithmetic right shift** (`SRA`, `SRAI`) must copy the sign bit into the new upper bits. We do this by building a 64-bit value `{32{src1[31]}}, src1` and shifting it right, then taking the low 32 bits.
- **LUI** puts the immediate in the top 20 bits. **AUIPC** adds the immediate to the PC. **JAL** and **JALR** write `PC + 4` (the return address) to `rd`.
- The screenshot shows the log `Simulation PASSED!!!` and `TLV Exit Code: 0`. The diagram is now very large because of all the new decode and ALU signals.

---

## Exercise 8 – Redirect loads

### Task
<p align="center"><img src="lab5_ques_redirectload.png" alt="Lab redirect loads" width="450"></p>

**What we are doing**
1. Clear `$valid` in the **shadow of a load**, like for a branch.
2. Select the PC from **3 instructions ago** for the load redirect.
3. Debug and save.

```tlv
// Branch redirect: 3 cycles ago. Load redirect: restart after the load.
$pc[31:0] = >>1$reset ? 32'd0 :
            >>3$valid_taken_br ? >>3$br_tgt_pc :
            >>3$valid_load     ? >>3$inc_pc :
                                 >>1$inc_pc;
```
The first three lines are visible in the screenshot of Exercise 10 (the end of the PC mux is cut off). The default `>>1$inc_pc` follows Exercise 5 (PC increments every cycle). The matching `$valid` rule (not visible) clears `$valid` for the two instructions after a valid load, like for a branch:
```tlv
$valid_load = $valid && $is_load;
$valid = !$reset && !(>>1$valid_taken_br || >>2$valid_taken_br ||
                      >>1$valid_load     || >>2$valid_load);
```
**Analysis**
- A load gets its data late (stage `@5`), so the two instructions behind it cannot use it. They are cleared with `$valid`, the same trick as the branch shadow.
- After the load, fetching **restarts from the instruction right after the load**, which is `>>3$inc_pc` (the PC of the load, three instructions ago, plus 4). Compare with a taken branch, which restarts from `>>3$br_tgt_pc`.
- The slide's red wire shows this extra path into the PC MUX.

---

## Exercise 9 – Load data and data memory

### Task – load data
<p align="center"><img src="lab5_ques_loaddata.png" alt="Lab load data" width="450"></p>

**What we are doing**
1. For loads and stores (`$is_load` / `$is_s_instr`), compute the **same result as for `addi`** (base register + immediate = the memory address).
2. Add the **register-file write-data MUX** so that it selects `$ld_data` for `!$valid` instructions.
3. **Enable the write of `$ld_data` 2 instructions after a valid `$load`.**
4. Confirm save.

### Task – data memory
<p align="center"><img src="lab5_ques_loaddata2.png" alt="Lab load data - dmem" width="450"></p>

**What we are doing**
1. Uncomment `//m4+dmem(@4)`. The data memory `dmem` is a mini 1-read/write memory with **16 entries, 32 bits wide**.
2. Connect its interface signals (`$dmem_wr_en`, `$dmem_addr[3:0]`, `$dmem_wr_data[31:0]`, `$dmem_rd_en`, `$dmem_rd_index[5:0]`, output `$dmem_rd_data`), using **address bits `[5:2]`** to perform loads and stores (when valid).

```tlv
@3
   // Loads and stores compute address = base + offset, like ADDI
   $is_load = ...;   // load instructions
   $result[31:0] = ... ($is_load || $is_s_instr) ? $src1_value + $imm : ...;

@4
   $dmem_wr_en = $is_s_instr && $valid;
   $dmem_addr[3:0] = $result[5:2];
   $dmem_wr_data[31:0] = $src2_value;
   $dmem_rd_en = $is_load;
   $dmem_rd_index[5:0] = $result[5:2];

@5
   $ld_data[31:0] = $dmem_rd_data;

// Register file write: normal instructions, or load data 2 instructions later
$rf_wr_en = ($rd_valid && $valid && $rd != 5'd0) || >>2$valid_load;
$rf_wr_index[4:0] = !$valid ? >>2$rd : $rd;
$rf_wr_data[31:0] = !$valid ? >>2$ld_data : $result;
```
This code is written from the two slides (no screenshot shows these lines), so test it in Makerchip and compare it with your file.

**Analysis**
- The address is `base + offset`, the same adder as `ADDI`, so the ALU does not need a new operation for loads and stores.
- The memory has only 16 words, so only 4 address bits are used. The byte address is divided by 4 by taking bits `[5:2]`, the same idea as the instruction memory.
- The load data `$ld_data` is ready in stage `@5`. By then, the next two instructions are invalid (the shadow from Exercise 8), and their register-file write slots are free. So the register-file MUX uses `!$valid` to pick `>>2$ld_data` and write it to `>>2$rd`: the **load data is written 2 instructions after the load**.
- Stores write `$src2_value` (the register to store) to memory only when valid.

---

## Exercise 10 – Load/store in the program

### Task
<p align="center"><img src="lab5_ques_store_program.png" alt="Lab load store in program" width="450"></p>

**What we are doing**
- Modify the test program to **store the final result to address 4**, then **load it into `x15`**:
  `m4_asm(SW, r0, r10, 100)` and `m4_asm(LW, r15, r0, 100)`.
- Update the passing condition to look at `xreg[15]`.
- Debug: does the loop fall through properly and execute the store/load?

```tlv
m4_asm(ADD, r10, r0, r0)        // Initialize r10 (a0) to 0.
// Function:
m4_asm(ADD, r14, r10, r0)       // Initialize sum register a4 with 0x0
m4_asm(ADDI, r12, r10, 1010)    // Store count of 10 in register a2.
m4_asm(ADD, r13, r10, r0)       // Initialize intermediate sum register a3 with 0
// Loop:
m4_asm(ADD, r14, r13, r14)      // Incremental addition
m4_asm(ADDI, r13, r13, 1)       // Increment intermediate register by 1
m4_asm(BLT, r13, r12, 1111111111000) // If a3 < a2, branch back to the loop
m4_asm(ADD, r10, r14, r0)       // Store final result to register a0
m4_asm(SW, r0, r10, 100)        // store r10 at address 4
m4_asm(LW, r15, r0, 100)        // load it back into r15
m4_define_hier(['M4_IMEM'], M4_NUM_INSTRS)

// Passing condition now watches x15
*passed = |cpu/xreg[15]>>5$value == (1+2+3+4+5+6+7+8+9);
```
The first `m4_asm` lines and the two new lines are visible in the screenshot. The passing condition is written from the slide (it is below the visible part).

<p align="center"><img src="lab5_soln_store_program.png" alt="Load store program output" width="450"></p>

**Output analysis**
- The VIZ window shows the finished run at cycle 60. In the register file panel, `10: 45` (the sum) and `15: 45(15)` appear: `x15` now holds `45`, and the `(15)` shows its previous value (`15`, its reset value) before the load.
- In the **Mini DMem** panel, entry `1: 45` shows that the sum was stored in data memory. Address `4` divided by 4 is word `1`, which matches the `[5:2]` address bits.
- So the full path works: the loop computes `45` in `x10`, `SW` stores it, and `LW` loads it into `x15`. Because the load result arrives late, this also tests the load redirect and the register-file write of `$ld_data`.
- The editor shows the PC mux with `>>3$valid_taken_br` and `>>3$valid_load`.
- The diagram shows the CPU with `/imem`, `/xreg[31:0]` and `/dmem[15:0]`.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Exercise 11 – Jumps

### Task
<p align="center"><img src="lab5_ques_jumps.png" alt="Lab jumps" width="450"></p>

**What we are doing**
1. Define `$is_jump` (JAL or JALR) and, like `$taken_br`, create invalid cycles after it.
2. Compute `$jalr_tgt_pc` (SRC1 + IMM).
3. Select the correct `$pc` for **JAL** (`>>3$br_tgt_pc`) and **JALR** (`$jalr_tgt_pc`).
4. Save.

```tlv
// a jump is JAL or JALR
$is_jump = $is_jal || $is_jalr;

// Branch target; also the JAL target
$br_tgt_pc[31:0] = $pc + $imm;

// JALR target: SRC1 + IMM
$jalr_tgt_pc[31:0] = $src1_value + $imm;
```
The `$is_jump` and `$br_tgt_pc` lines are visible in the screenshot below. The `$jalr_tgt_pc` line and the PC selection are written from the slide:
```tlv
$valid_jump = $valid && $is_jump;
$pc[31:0] = >>1$reset ? 32'd0 :
            >>3$valid_taken_br ? >>3$br_tgt_pc :
            >>3$valid_jump && >>3$is_jal  ? >>3$br_tgt_pc :
            >>3$valid_jump && >>3$is_jalr ? >>3$jalr_tgt_pc :
            >>3$valid_load ? >>3$inc_pc :
                             >>1$inc_pc;
```
<p align="center"><img src="lab5_soln_jumps.png" alt="Jumps output" width="450"></p>

**Output analysis**
- A jump changes the PC like a taken branch, so it also creates **invalid cycles** after it. That is why `$is_jump` is used like `$taken_br`.
- **JAL** jumps to `PC + imm`. That is the same adder as the branch target, so the comment says "Branch target; also the JAL target" and the same `$br_tgt_pc` is reused.
- **JALR** jumps to `SRC1 + IMM`, so it needs its own adder (`$jalr_tgt_pc`), because its base is a register, not the PC.
- Both JAL and JALR also write `PC + 4` into `rd` (the return address). This was added to the ALU in Exercise 7.
- The decode lines in the screenshot (`$is_sub`, `$is_sll`, `$is_slt`, `$is_sltu`, `$is_xor`, `$is_srl`, `$is_sra`, `$is_or`, `$is_and`) match the R-type patterns from `{funct7[5], funct3, opcode}`, and `$rd_valid` has a comment saying loads write the register file later.
- The `@2` register file read lines (`$rf_rd_en1 = $rs1_valid`, `$rf_rd_index1 = $rs1`, and the same for 2) are also visible.
- The diagram now shows `/xreg[31:0]` and `/dmem[15:0]` blocks next to `|cpu`.
- Log shows `Simulation PASSED!!!` and `TLV Exit Code: 0`.

---

## Final CPU code

This is the final working CPU for the "sum 1 to 9" program. It is saved in the repository as [`final_output_code.v`](final_output_code.v).


**What this final version does**
- **Stages:** `@0` next PC, `@1` instruction memory read, `@2` instruction capture and decode, `@3` register read with bypass, `@4` ALU, branch, `$valid` and register write.
- **Next PC:** reset gives `0`, a **valid taken branch from 4 cycles ago** gives `>>4$br_tgt_pc`, otherwise `>>1$pc + 4`.
- **Why 3 invalid instructions:** the branch is only resolved in `@4`, while the PC is chosen in `@0`. In between, three more instructions have been fetched down the wrong path, so `$valid` is cleared for the three instructions after a valid taken branch: `!(>>1$valid_taken_br || >>2$valid_taken_br || >>3$valid_taken_br)`.
- **Valid branches only:** `$valid_taken_br = $valid && $taken_br`, and the register file is only written when `$valid && $rd_valid && ($rd != 5'd0)`.
- **Bypass:** in `@3`, if the previous instruction writes the register we are reading, we take its `>>1$result` instead of the old register file data.
- **Register file:** `m4+rf(@3, @4)` reads in `@3` and writes in `@4`. `m4+imem(@1)` is the instruction memory, and `m4+cpu_viz(@4)` shows the VIZ window.
- **Testbench:** `*passed = |cpu/xreg[10]>>5$value == (1+2+...+9)`, so the simulation passes when `x10` holds `45`.
- The stage numbers here differ from some of the earlier exercise screenshots because the design was re-staged and finished at the end. This final version decodes and executes only what the sum program needs (`ADD`, `ADDI` and the branches). The other decoders, the complete ALU, loads, stores and jumps from the exercises above can be added the same way.

---

## Summary of learning

- A **valid signal** marks which cycles contain a real instruction. With `$valid` only every 3rd cycle, each instruction gets 3 cycles; later, `$valid` is high every cycle except in the **shadow** of a branch, jump or load.
- A taken branch is only known late in the pipeline, so the **two instructions fetched after it are invalid**. Only **valid** branches may redirect the PC (`$valid_taken_br = $valid && $taken_br`).
- Registers must only be written by **valid** instructions, and **x0 stays zero**.
- `>>N` connects an instruction to the instruction N steps before it (waterfall logic).
- **Retiming** (moving logic to another stage) does not change behaviour.
- The **register file bypass** forwards the previous result when the next instruction reads the same register.
- The complete ALU needs **intermediate results** for unsigned compare and for the **arithmetic right shifts** (sign extension).
- **Loads** are late: the next two instructions are cleared, fetching restarts after the load (`>>3$inc_pc`), and the load data is written two instructions later using a free register-file write slot.
- **Stores** write memory, and the memory address is `base + offset`, using address bits `[5:2]` for word access.
- **JAL** reuses the branch target adder, **JALR** needs `SRC1 + IMM`, and both write `PC + 4` to `rd`.
- **Hazards:** a **data hazard** happens when an instruction reads a register before the previous instruction has written it (fixed by spacing instructions out or by the bypass). A **control hazard** happens because a branch is only resolved late (fixed by cancelling the instructions fetched after it).
- **Decode** is a set of `==?` compares on `{funct7[5], funct3, opcode}`. All loads can be decoded from the opcode alone.
- The **final CPU** puts fetch, decode, register read, execute and write in stages `@0` to `@4`, resolves branches in `@4` and cancels the 3 instructions behind a valid taken branch.

## How to run

1. Open [makerchip.com](https://makerchip.com) and load the RISC-V course template for this lab.
2. Paste the code of an exercise into the right stage of the `|cpu` pipeline (`@0`, `@1`, `@2`, ...), keeping 3-space indentation and no tabs.
3. Click **E → Compile**.
4. Check the **Diagram**, **Waveform**, **VIZ** and **Log** (`Simulation PASSED!!!`).

*Course material: Redwood EDA.*
