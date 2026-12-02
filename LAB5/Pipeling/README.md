# RISC-V MYTH Workshop: Lab 5 (Pipelining)

Pipelined RV32I CPU built step by step in **TL-Verilog** and simulated in **Makerchip**. Each lab below shows the task, what was changed in the code, and the result.

Final source: [`final_output_code.v`](LAB5/Pipeling/final_output_code.v)

**Pipeline stages in the final design**

| Stage | Work done |
|-------|-----------|
| `@0` | PC mux (increment or redirect) |
| `@1` | Instruction fetch and decode |
| `@2` | Register file read, branch target |
| `@3` | ALU, branch condition, `$valid`, register write |
| `@4` | Data memory read/write |
| `@5` | Load data (`$ld_data`) |

In TL-Verilog, `>>N` means "N instruction slots earlier".

---

## Lab 1: 3-Cycle `$valid`

**Task:** let one instruction enter the CPU every 3 cycles, so each one finishes before the next starts.

**What was done:** `$start` pulses once, the first cycle after reset ends. `$valid` is 0 in reset, 1 on `$start`, and otherwise repeats the value from 3 cycles ago.

```
$start = !$reset && >>1$reset;
$valid = $reset ? 1'b0 :
         $start ? 1'b1 :
                  >>3$valid;
```

![Lab 1 task](LAB5/Pipeling/Lab5_ques_3cycleinvalid.png)

**Result:** `$valid` pulses every 3 cycles.

![Lab 1 result](LAB5/Pipeling/Lab5_soln_3cycleinvalid.png)

---

## Lab 2: 3-Cycle RISC-V

**Task:** make the pipeline respect `$valid`, and split the logic into stages.

**What was done:**
- Register file writes happen only for valid instructions.
- A branch redirects the PC only if it is valid (`$valid_taken_br = $valid && $taken_br`).
- The PC mux looks back 3 slots (`>>3`), because valid instructions are 3 cycles apart.
- Logic is split into `@1` (decode), `@2` (register read) and `@3` (ALU and write), with `m4+rf(@2, @3)`.

```
$pc = >>1$reset          ? 32'd0 :
      >>3$valid_taken_br ? >>3$br_tgt_pc :
                           >>3$inc_pc;
```

![Lab 2 task, part 1](LAB5/Pipeling/lab5_ques_cycleRISCV1.png)
![Lab 2 task, part 2](LAB5/Pipeling/lab5_ques_cycleRISCV2.png)

**Result:**

![Lab 2 result](LAB5/Pipeling/lab5_soln_cycleRISCV2.png)

---

## Lab 3: Register File Bypass

**Task:** a result is written to the register file two instructions after it is computed. A dependent instruction must not read the old value.

**What was done:** the ALU inputs take the previous instruction's write data when it is writing the register being read.

```
$src1_value = (>>1$rf_wr_en && (>>1$rf_wr_index == $rf_rd_index1))
              ? >>1$rf_wr_data : $rf_rd_data1;
```

With 3-cycle valid this has no effect yet. It starts to matter in the next lab.

![Lab 3 task, part 1](LAB5/Pipeling/lab5_ques_registerfilebypass.png)
![Lab 3 task, part 2](LAB5/Pipeling/lab5_ques_registerfilebypass2.png)

Hazard waterfall diagrams:

![Hazard waterfall 1](LAB5/Pipeling/diagram%20_waterfall_hazard.png)
![Hazard waterfall 2](LAB5/Pipeling/diagram_waterfall_hazard2.png)

**Result:**

![Lab 3 result](LAB5/Pipeling/lab5_soln_registerfilebypass2.png)

---

## Lab 4: Branches (full-speed pipeline)

**Task:** feed a new instruction every cycle. The 2 instructions fetched behind a taken branch are on the wrong path and must be discarded.

**What was done:**
- `$valid` moved to `@3`. It is cleared if either of the previous two instructions was a valid taken branch.
- The PC now increments every cycle (`>>1$inc_pc`). The branch redirect stays 3-cycle (`>>3`).

```
$valid = !$reset && !(>>1$valid_taken_br || >>2$valid_taken_br);
```

![Lab 4 task](LAB5/Pipeling/lab5_ques_branch.png)

Pipeline waterfall logic:

![Waterfall logic](LAB5/Pipeling/waterfall_logic.png)

**Result:**

![Lab 4 result](LAB5/Pipeling/lab5_ans_branch.png)

---

## Lab 5: Complete Instruction Decode

**Task:** decode every RV32I instruction (except FENCE, ECALL, EBREAK).

**What was done:** `$dec_bits = {$funct7[5], $funct3, $opcode}` is matched with `==?` for each instruction, where `x` is a wildcard. All loads are decoded together from the opcode (`$is_load`). Unused signals are silenced with `BOGUS_USE`.

```
$dec_bits[10:0] = {$funct7[5], $funct3, $opcode};
$is_addi = ($dec_bits ==? 11'bx_000_0010011);
$is_sub  = ($dec_bits ==? 11'b1_000_0110011);
$is_load = ($opcode == 7'b0000011);
```

![Lab 5 task](LAB5/Pipeling/lab_5_ques_instructionDecode.png)

**Result:**

![Lab 5 result](LAB5/Pipeling/lab_5_ans_instructionDecode.png)

---

## Lab 6: Complete ALU

**Task:** assign `$result` for all remaining instructions.

**What was done:** every instruction now has its formula in the `$result` mux. SLT, SLTI, SRA and SRAI need helper signals (`$sltu_rslt`, `$sltiu_rslt`, `$sext_src1`, `$sra_rslt`, `$srai_rslt`). `$rd_valid` now covers every instruction that writes a register.

```
$sltu_rslt[31:0] = {31'b0, $src1_value < $src2_value};
$sext_src1[63:0] = { {32{$src1_value[31]}}, $src1_value };
$sra_rslt[63:0]  = $sext_src1 >> $src2_value[4:0];
```

![Lab 6 task](LAB5/Pipeling/lab5_ques_completeALUcode.png)

**Result:**

![Lab 6 result](LAB5/Pipeling/lab5_soln_completeALUcode.png)

---

## Lab 7: Redirect Loads

**Task:** treat a load like a branch. Its data arrives late, so the 2 instructions behind it are discarded and refetched.

**What was done:**
- `$valid_load = $valid && $is_load`, and `$valid` is also cleared by `>>1$valid_load` and `>>2$valid_load`.
- The PC mux selects the instruction after the load (`>>3$inc_pc`) to restart fetching.

```
>>3$valid_load ? >>3$inc_pc :
```

![Lab 7 task](LAB5/Pipeling/lab5_ques_redirectload.png)

---

## Lab 8: Load Data (loads and stores)

**Task:** read and write the data memory.

**What was done:**
- Loads and stores compute their address like ADDI (`$src1_value + $imm`).
- `m4+dmem(@4)` is connected using address bits `[5:2]`, active only for valid instructions. `$ld_data` comes out in `@5`.
- The register file write-data mux picks `$ld_data` for a valid load two slots later (`>>2`).

```
$dmem_wr_en     = $valid && $is_s_instr;
$dmem_addr[3:0] = $result[5:2];
$dmem_rd_en     = $valid && $is_load;
$rf_wr_data     = >>2$valid_load ? >>2$ld_data : $result;
```

![Loads and stores slide](LAB5/Pipeling/lab5_load_stores1.png)
![Loads timing slide](LAB5/Pipeling/lab5_load_stores2.png)
![Lab 8 task, part 1](LAB5/Pipeling/lab5_ques_loaddata.png)
![Lab 8 task, part 2](LAB5/Pipeling/lab5_ques_loaddata2.png)

---

## Lab 9: Load/Store in Program

**Task:** store the final result to address 4, load it back into `x15`, and test `x15`.

**What was done:** two instructions were added after the loop, and the passing condition now reads `xreg[15]`.

```
m4_asm(SW, r0, r10, 100)   // store r10 at address 4
m4_asm(LW, r15, r0, 100)   // load it back into r15

*passed = |cpu/xreg[15]>>5$value == (1+2+3+4+5+6+7+8+9);
```

![Lab 9 task](LAB5/Pipeling/lab5_ques_store_program.png)

**Result:**

![Lab 9 result](LAB5/Pipeling/lab5_soln_store_program.png)

---

## Lab 10: Jumps

**Task:** support JAL (jump to `PC + imm`) and JALR (jump to `src1 + imm`).

**What was done:**
- `$is_jump = $is_jal || $is_jalr`, and jumps clear `$valid` in the next 2 slots, like branches.
- `$jalr_tgt_pc = $src1_value + $imm`.
- JAL reuses `$br_tgt_pc`. The PC mux selects the right target for each jump. Both jumps write `PC + 4` to `rd`.

```
>>3$valid_jal  ? >>3$br_tgt_pc :
>>3$valid_jalr ? >>3$jalr_tgt_pc :
```

![Jumps slide](LAB5/Pipeling/lab5_jump.png)
![Lab 10 task](LAB5/Pipeling/lab5_ques_jumps.png)

**Result:**

![Lab 10 result](LAB5/Pipeling/lab5_soln_jumps.png)

---

## Repository Structure

```
LAB5/
└── Pipeling/
    ├── final_output_code.v                 # Final TL-Verilog source (all labs)
    │
    ├── Lab5_ques_3cycleinvalid.png         # Lab 1: task
    ├── Lab5_soln_3cycleinvalid.png         # Lab 1: result
    │
    ├── lab5_ques_cycleRISCV1.png           # Lab 2: task
    ├── lab5_ques_cycleRISCV2.png
    ├── lab5_soln_cycleRISCV2.png           # Lab 2: result
    │
    ├── lab5_ques_registerfilebypass.png    # Lab 3: task
    ├── lab5_ques_registerfilebypass2.png
    ├── lab5_soln_registerfilebypass2.png   # Lab 3: result
    ├── diagram _waterfall_hazard.png       # Lab 3: hazard diagrams
    ├── diagram_waterfall_hazard2.png
    │
    ├── lab5_branch.png                     # Lab 4: slide
    ├── lab5_ques_branch.png                # Lab 4: task
    ├── lab5_ans_branch.png                 # Lab 4: result
    ├── waterfall_logic.png                 # Lab 4: waterfall diagram
    │
    ├── lab_5_ques_instructionDecode.png    # Lab 5: task
    ├── lab_5_ans_instructionDecode.png     # Lab 5: result
    │
    ├── lab5_ques_completeALUcode.png       # Lab 6: task
    ├── lab5_soln_completeALUcode.png       # Lab 6: result
    │
    ├── lab5_ques_redirectload.png          # Lab 7: task
    │
    ├── lab5_load_stores1.png               # Lab 8: slides
    ├── lab5_load_stores2.png
    ├── lab5_ques_loaddata.png              # Lab 8: task
    ├── lab5_ques_loaddata2.png
    │
    ├── lab5_ques_store_program.png         # Lab 9: task
    ├── lab5_soln_store_program.png         # Lab 9: result
    │
    ├── lab5_jump.png                       # Lab 10: slide
    ├── lab5_ques_jumps.png                 # Lab 10: task
    └── lab5_soln_jumps.png                 # Lab 10: result
```

Naming: `ques` is the task slide, `soln` / `ans` is the Makerchip result.

---

## How to Run

1. Open [Makerchip](https://makerchip.com).
2. Paste the code from [`final_output_code.v`](LAB5/Pipeling/final_output_code.v) into the editor.
3. Compile and simulate, then check the **LOG** tab for `Simulation PASSED`.
4. In **VIZ**, check that `x10` and `x15` hold 45 (the sum of 1 to 9).

---

## Tools

TL-Verilog, M4 macros, Makerchip, SandPiper, Verilator.

Based on the *RISC-V MYTH Workshop* by Redwood EDA and VSD: <https://github.com/stevehoover/RISC-V_MYTH_Workshop>

