# Combinational, Sequential, Pipelined & Validity Logic Lab 3 – TL-Verilog on Makerchip

Hands-on lab from the **Redwood EDA / Makerchip** course. The lab builds circuits in **Transaction-Level Verilog (TL-Verilog)** in four steps: combinational logic, sequential logic (counter, Fibonacci, calculator with memory), pipelines (stages, retiming, 2-cycle calculator, error-flag pipeline), and validity with clock gating, a single-value memory calculator and behavioral hierarchy. Each circuit is simulated in the Makerchip IDE and understood from its diagram and waveform.

**Tool:** [Makerchip IDE](https://makerchip.com) (browser based, no install)
**Language:** TL-Verilog
**Result:** All exercises compile and show `Simulation PASSED!!!`

---

## Key idea of this lab

Combinational logic = **output depends only on the current inputs** (no memory, no clock-based state).

TL-Verilog makes this easy:
- No need to declare signals like in Verilog. `$out`, `$in1` are created just by using them.
- No need to drive inputs. Makerchip supplies **random stimulus** (and shows a warning about it).
- `*passed = *cyc_cnt > 40;` ends the simulation after 40 cycles, and `*failed = 1'b0;` means no failure condition.

---

## Repository structure

All images are stored next to this README, grouped by topic (this README lives in the `lab3` folder):

```
RISCV/
└── lab3/
    ├── README.md
    ├── Combinational/     # Exercises 1–4 (gates, vector, MUX, calculator)
    ├── Sequential/        # Exercises 5–6 (counter, sequential calculator) + theory slides
    ├── Pipeline logic/    # Exercises 7–9 (pipeline, 2-cycle calculator, error flags) + theory slides
    ├── Validity/          # Exercises 10–11 (validity, memory calculator) + theory slides
    └── Hearchical/        # Exercise 12 (behavioral hierarchy)
```

Naming used for screenshots: `Q_...` / `..._ques_...` = question slide, `A_...` / `..._ans_...` / `..._soln_...` = my Makerchip answer, `photo-collage` = several theory slides combined in one image.

---

## Exercise 1 – Inverter and 2-input gates

### Task
<p align="center"><img src="Combinational/Q_Exercise1.png" alt="Exercise 1 question" width="450"></p>

### 1A. Inverter
```tlv
$out = ! $in1;
```
<p align="center"><img src="Combinational/Eexersice1_inverter.png" alt="Inverter output" width="450"></p>

**What we are doing**
- One input `$in1`, one output `$out`, connected with a NOT operator `!`.

**Output analysis**
- The diagram shows a single wire from `$in1` to `$out`.
- In the waveform, `$out` is always the exact opposite of `$in1`. When `$in1 = 0`, `$out = 1`, and the other way round.
- `$reset` is high for the first few cycles and then goes low. After that, the circuit behaves normally.
- Log shows `Simulation PASSED!!!`.

### 1B. AND, OR, XOR gates
```tlv
$out_and = $in1 && $in2;
$out_or  = $in1 || $in2;
$out_xor = $in1 ^  $in2;
```
<p align="center"><img src="Combinational/Exercise1_operator.png" alt="Gates output" width="450"></p>

**What we are doing**
- Three 2-input gates built from the same two inputs, `$in1` and `$in2`.

**Output analysis**

| $in1 | $in2 | AND | OR | XOR |
|------|------|-----|----|-----|
| 0 | 0 | 0 | 0 | 0 |
| 0 | 1 | 0 | 1 | 1 |
| 1 | 0 | 0 | 1 | 1 |
| 1 | 1 | 1 | 1 | 0 |

- `$out_and` goes high only when both inputs are high.
- `$out_or` stays low only when both inputs are low.
- `$out_xor` goes high when the inputs are different.
- The diagram shows `$in1` and `$in2` fanning out to all three outputs. Hardware-wise, three gates work in parallel.

---

## Exercise 2 – Vectors

### Task
<p align="center"><img src="Combinational/Q_Exercise2_vector.png" alt="Exercise 2 question" width="450"></p>

```tlv
$out[4:0] = $in1[3:0] + $in2[3:0];
```
<p align="center"><img src="Combinational/A_Exercise2_vector.png" alt="Vector addition output" width="450"></p>

**What we are doing**
- `[4:0]` makes a **5-bit vector**, `[3:0]` means 4-bit inputs.
- Arithmetic operators treat vectors as **binary numbers**, so `+` is a real 4-bit adder.
- Output is 5 bits wide so that the **carry** has a place to go (max 15 + 15 = 30).

**Output analysis**
- Waveform values are in hex. Example: `$in1 = 7`, `$in2 = 5` gives `$out = 0c` (7 + 5 = 12 = 0xC).
- When the sum is more than 15 (needs the 5th bit), `$out` goes above `0f`, for example `1e` (= 30) for F + F. This shows the carry bit working.
- The diagram shows two inputs merging into one `$out` through an adder.

---

## Exercise 3 – 2:1 Multiplexer (MUX)

### Task
<p align="center"><img src="Combinational/Q_Exercise3_MUX.png" alt="Exercise 3 question" width="450"></p>

### 3A. 1-bit MUX
```tlv
$out = $sel ? $in1 : $in0;
```
<p align="center"><img src="Combinational/A_Exercise3_MUX.png" alt="1-bit MUX output" width="450"></p>

### 3B. 4-bit (vector) MUX
```tlv
$out[3:0] = $sel ? $in1[3:0] : $in0[3:0];
```
<p align="center"><img src="Combinational/A_Exercise3_MUX2.png" alt="4-bit MUX output" width="450"></p>

**What we are doing**
- A MUX picks one of two inputs using a select line. The `? :` (ternary) operator describes exactly this.
- `$sel = 0` selects `$in0`, `$sel = 1` selects `$in1`.

**Output analysis**
- In the diagram, `$in0`, `$in1` and `$sel` all feed into `$out`.
- In the waveform, whenever `$sel = 0`, `$out` copies `$in0` (example in the 4-bit version: `$in0 = 3`, `$out = 3`).
- Whenever `$sel` goes to 1, `$out` switches to follow `$in1`.
- The 4-bit version does the same thing, but for the whole 4-bit bus at once.

---

## Exercise 4 – Combinational Calculator

### Task
<p align="center"><img src="Combinational/Q_Exercise4_Calculator.png" alt="Calculator question" width="450"></p>

<p align="center"><img src="Combinational/Q_Exercise4_calculator.png" alt="Calculator question 2" width="450"></p>

```tlv
// Input operands (keep values small)
$val1[31:0] = $rand1[3:0];
$val2[31:0] = $rand2[3:0];

// Arithmetic operations
$sum[31:0]  = $val1 + $val2;
$diff[31:0] = $val1 - $val2;
$prod[31:0] = $val1 * $val2;

// Avoid division by zero
$quot[31:0] = ($val2 != 0) ? ($val1 / $val2) : 0;

// 4:1 MUX selected by $op[1:0]
$out[31:0] = ($op == 0) ? $sum  :
             ($op == 1) ? $diff :
             ($op == 2) ? $prod :
                          $quot;
```
<p align="center"><img src="Combinational/A_Exercise4_Calculator.png" alt="Calculator output" width="450"></p>

**What we are doing**
- Four arithmetic blocks (`+`, `-`, `*`, `/`) all run **in parallel** on the same two inputs.
- A 4:1 MUX, controlled by the 2-bit `$op` (encoded select), chooses which result goes to `$out`.
- `$rand1[3:0]` and `$rand2[3:0]` are zero-extended into 32-bit values to keep the numbers small and easy to read.
- Division by zero is guarded using a ternary, so `$quot` returns 0 instead of an undefined value.

**Output analysis**

| `$op` | Operation | `$out` equals |
|-------|-----------|---------------|
| 0 | add | `$sum` |
| 1 | subtract | `$diff` |
| 2 | multiply | `$prod` |
| 3 | divide | `$quot` |

- In the waveform, `$out` always matches the signal chosen by `$op`, and changes when `$op` changes.
- All of `$sum`, `$diff`, `$prod`, `$quot` keep updating every cycle, even when not selected. This is how parallel hardware behaves; the MUX only chooses which one to show.
- When `$val1 < $val2`, `$diff` shows large values like `ffff_fffa`. This is the **32-bit two's complement** form of a negative number.
- When `$val2 = 0000_0000`, `$quot` shows `0000_0000`, so the divide-by-zero guard works.
- The diagram shows two inputs going to four operation blocks, then to one MUX and `$out`.

---

# Part 2 – Sequential Logic

## Theory: what changes compared to combinational logic?

- Sequential logic is **sequenced by a clock**. The circuit has **memory (state)**, so output depends on current inputs **and** what happened before.
- A **D flip-flop** copies *next state* to *state* on every **rising clock edge**.
- A **reset** signal forces the circuit into a **known starting state**.
- In TL-Verilog, `>>1$sig` means "the value of `$sig` from **1 cycle ago**" (the flip-flop output). `>>2$sig` means 2 cycles ago.

Number format used in the code: `16'hF0` = 16-bit, hexadecimal, value F0.

| Syntax | Meaning |
|--------|---------|
| `'0` | all 0s (width from context) |
| `'X` | all don't-care bits |
| `16'd5` | 16-bit decimal 5 |
| `5'b00XX1` | 5-bit value with don't-care bits |
| `1` | 32-bit signed 1 |

Simulator notes: widths that don't match are **zero-extended or truncated without warning**, and the simulation is **2-state (no X values)**.

All the theory slides together:

<p align="center"><img src="Sequential/photo-collage.png.png" alt="Sequential theory collage" width="600"></p>

---

## Exercise 5 – Free-running counter

### Task
<p align="center"><img src="Sequential/Lab3_ques_counter.png" alt="Counter question" width="450"></p>

```tlv
// 32-bit free-running counter
$cnt[31:0] = $reset ? 0 : (>>1$cnt + 1);
```
<p align="center"><img src="Sequential/lab3_soln_counter.png" alt="Counter output" width="450"></p>

**What we are doing**
- A 32-bit register `$cnt` that adds 1 to its own previous value every clock cycle.
- `$reset ? 0 : ...` is a MUX: while reset is active the counter is loaded with 0, otherwise it counts.
- `>>1$cnt` is the feedback from the flip-flop output back to the adder.

**Output analysis**
- Waveform: `$cnt` goes `0000_0000 → 0001 → 0002 → 0003 → ... → 000a`, increasing by exactly **1 on every clock**.
- The value only changes with the clock, not at random times. This is the main difference from combinational logic.
- The diagram shows `$reset` and `$cnt` in stage `@0` and a feedback path coming from stage `@1`. The `@1` block is the flip-flop (previous-cycle value) that feeds the adder.
- `$reset` is low in the visible window, so the counter runs freely. A high reset would bring it back to 0.
- Log shows `Simulation PASSED!!!`.

### Reference example – Fibonacci sequence (1, 1, 2, 3, 5, 8, ...)
```tlv
$num[31:0] = $reset ? 1 : (>>1$num + >>2$num);
```
- Each new number is the sum of the **previous two**, so the circuit needs **two flip-flops in a chain** (values from 1 and 2 cycles ago).
- On reset, `$num` is set to 1. The same MUX + adder + feedback structure as the counter is used, just with one more register.
- This is shown in the right half of the counter task slide above.

---

## Exercise 6 – Sequential calculator (calculator with memory)

### Task
<p align="center"><img src="Sequential/Lab3_ques_sequential_Cal.png" alt="Sequential calculator question" width="450"></p>

**Idea:** A real calculator remembers the last result and uses it in the next calculation. So the combinational calculator from Exercise 4 is changed so that:
- `$val1` = the **previous** result (`>>1$out`), fed back through a flip-flop,
- `$out` is reset to zero (`32'b0`) when `$reset` is active.

```tlv
// Arithmetic operations
$sum[31:0]  = $val1 + $val2;
$diff[31:0] = $val1 - $val2;
$prod[31:0] = $val1 * $val2;

// Division
$quot[31:0] = ($val2 != 0) ? ($val1 / $val2) : 0;

// Select operation and reset output
$out[31:0] = $reset ? 32'b0 :
             ($op[1:0] == 2'b00) ? $sum  :
             ($op[1:0] == 2'b01) ? $diff :
             ($op[1:0] == 2'b10) ? $prod :
                                   $quot;
```
Lines above the visible part of the screenshot (feedback input, as per the task slide):
```tlv
$val1[31:0] = >>1$out;        // previous result
$val2[31:0] = $rand2[3:0];    // small random second operand
```
<p align="center"><img src="Sequential/Lab3_soln_sequential.png" alt="Sequential calculator output" width="450"></p>

**What we are doing**
- Same four operations (`+ - * /`) and the same 4:1 MUX selected by `$op` as before.
- New: the output goes through a **flip-flop** and comes back as `$val1`, giving the calculator memory.
- New: `$reset ? 32'b0 : ...` puts the calculator in a known state (output = 0) at start.

**Output analysis**
- The diagram now has an extra `@1` block (the flip-flop) that feeds `$out` back into the calculation. In the combinational version there was none.
- In the visible waveform, `$out`, `$prod`, `$quot` and `$val1` all stay `0000_0000`.
  - Reset starts the circuit at 0, so `$val1 = 0`.
  - With `$val1 = 0`, `$prod = 0 × val2 = 0` and `$quot = 0 / val2 = 0`. When `$op` selects multiply (2) or divide (3), the result is 0, so the stored value stays 0.
- Since `$val1 = 0`, the other signals are easy to check:
  - `$sum = $val2` (example: val2 = `5` gives sum `0005`, val2 = `d` gives sum `000d`).
  - `$diff = 0 − $val2` in 32-bit two's complement (example: val2 = `5` gives `fffb`, val2 = `d` gives `fff3`).
- A non-zero result is stored only when `$op` is 0 (add) or 1 (subtract) in a cycle after reset ends. From that point, the next calculation starts from the stored result, like pressing `+ 5` repeatedly on a real calculator.
- Log shows `Simulation PASSED!!!`.

---

# Part 3 – Pipelining

## Theory: what is a pipeline?

A pipeline splits a long calculation into **stages**, with flip-flops between the stages. Each stage does a small piece of work per clock, so the clock can run faster, and a new input can enter every cycle.

**Example – Pythagoras' theorem in hardware:** `c = sqrt(a² + b²)` is spread over three cycles: square → add → square root.

**Timing-abstract view:** in TL-Verilog we don't draw the flip-flops. We only say which **stage** (`@1`, `@2`, `@3`) each piece of logic belongs to, and the flip-flops and staged signals are **implied from context**.

**SystemVerilog vs TL-Verilog:** the same 3-stage pipeline needs about **3.5× less code** in TL-Verilog, because there are no signal declarations, no `always_ff` blocks and no manual `_C1/_C2/_C3` renaming.

```tlv
|calc
   @1
      $aa_sq[31:0] = $aa * $aa;
      $bb_sq[31:0] = $bb * $bb;
   @2
      $cc_sq[31:0] = $aa_sq + $bb_sq;
   @3
      $cc[31:0] = sqrt($cc_sq);
```

**Retiming is easy and safe:** moving logic to another stage (changing `@1` → `@0`, `@3` → `@4`) only changes where the flip-flops sit. **Staging is a physical attribute and does not change behaviour.**

**Why pipeline? High frequency.** With flip-flops only at the ends, the whole path (square → add → sqrt) must finish in one clock, so the clock must be slow. Adding flip-flops in the middle shortens each path, so the clock can be faster.

**Identifiers and types** (naming rules in TL-Verilog):

| Style | Meaning |
|-------|---------|
| `$lower_case` | pipe signal |
| `$CamelCase` | state signal |
| `$UPPER_CASE` | keyword signal |
| `$base64_value` | good (numbers come after letters) |
| `$bad_name_5` | bad (number ends a token) |
| `>>1` | numeric identifier, "ahead by 1" |

The first token must start with two alpha characters; these decide the style.

**Fibonacci in a pipeline** (1, 1, 2, 3, 5, 8, 13, ...):
```tlv
|fib
   @1
      $num[31:0] = *reset ? 1 : (>>1$num + >>2$num);
```
The next value is the sum of the previous two, so one adder gets feedback from 1 and 2 cycles back.

All pipeline theory slides together:

<p align="center"><img src="Pipeline%20logic/photo-collage.png.png" alt="Pipeline theory collage" width="600"></p>

---

## Exercise 7 – Counter and Calculator in a pipeline

### Task
<p align="center"><img src="Pipeline%20logic/Lab3_ques_pipeline%20_calculator.png" alt="Counter and calculator in pipeline question" width="450"></p>

**What we are doing**
- Put the calculator (Exercise 4) and the counter (Exercise 5) together inside **stage `@1` of a `|calc` pipeline**.
- Then check the log, diagram and waveform, and confirm that it saves.

```tlv
|calc
   @1
      // CIRCUIT 1: CALCULATOR
      $val1[31:0] = $rand1[3:0];
      $val2[31:0] = $rand2[3:0];

      $sum[31:0]  = $val1 + $val2;
      $diff[31:0] = $val1 - $val2;
      $prod[31:0] = $val1 * $val2;
      $quot[31:0] = ($val2 != 0) ? ($val1 / $val2) : 0;

      // Output selection (4:1 MUX on $op) ...
```
The counter (`$cnt = $reset ? 0 : (>>1$cnt + 1);`) sits in the same stage. Only the first part of the code is visible in the screenshot, so check the output-selection lines against your own file.

<p align="center"><img src="Pipeline%20logic/Lab3_ans_pipeline_calculator.png" alt="Counter and calculator pipeline output" width="450"></p>

**Output analysis**
- The diagram now shows a `|calc` pipeline box inside `/top`, with the calculator logic inside stage `@1`. `$reset` comes from `@0` outside the pipeline.
- Waveform signals are grouped under `|calc` as `@1$cnt`, `@1$diff`, `@1$op`, `@1$out`, `@1$prod`, `@1$quot`, `@1$rand1`, `@1$rand2`, `@1$sum` and so on. The `@1` in the name shows the stage each signal belongs to.
- `@1$cnt` counts up (`1, 2, 3, 4, 5, ...`) and returns to `0` when `$reset` goes high.
- `$out` follows the operation selected by `$op`. For example, at the cursor `$op = 1` and `$out` equals `$diff`.
- Behaviour is the **same as the earlier combinational calculator**. Putting logic in a pipeline stage does not change what it computes, it only gives it a place in time.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 8 – 2-Cycle Calculator

### Task
<p align="center"><img src="Pipeline%20logic/Lab3_ques_cycle_pipeline_calculator.png" alt="2-cycle calculator question" width="450"></p>

**Idea:** At high frequency the calculator may not finish in one cycle, so we **calculate only every other cycle**. The slide gives these steps:

1. Change the alignment of `$out` (so the result is fed back after 2 cycles, `>>2`).
2. Change the counter to **single-bit** (`1'b0`, toggling), to mark every other cycle.
3. Connect `$valid` (clears the alternate outputs).
4. Retime the MUX to `@2` (eases timing, **no functional change**).
5. Verify behaviour in the waveform.
6. Save.

```tlv
// Single-bit counter (toggles every cycle)
$cnt = $reset ? 1'b0 : !(>>1$cnt);

@2
   // Stage 2: valid signal
   $valid = >>1$cnt;

   // MUX and output control
   $out[31:0] = $reset ? 32'b0 :
                $valid ?
                   ((>>1$op == 2'b00) ? >>1$sum  :
                    (>>1$op == 2'b01) ? >>1$diff :
                    (>>1$op == 2'b10) ? >>1$prod :
                                        >>1$quot)
                : 32'b0;
```
The first input `$val1` takes the result from two cycles back (`>>2$out`, the red `>>2` feedback on the slide). That line is above the visible part of the screenshot, so check it against your file.

<p align="center"><img src="Pipeline%20logic/Lab3_ans_cycle_pipeline_calculator.png" alt="2-cycle calculator output" width="450"></p>

**Output analysis**
- **`$cnt` is 1 bit**, so it toggles `0, 1, 0, 1, ...`. `$valid` is `>>1$cnt`, so it is high on **every other cycle**.
- In the waveform, `@2$out` shows a real result only when `$valid = 1`. In the other cycle it is `0000_0000`. This is why the output looks like "value, 0, value, 0, ...".
- The arithmetic signals (`@1$sum`, `@1$diff`, `@1$prod`, `@1$quot`) are computed in `@1`, and the MUX that picks the result is in `@2`. They use `>>1` to read the `@1` values one stage later.
- Using `>>2$out` for `$val1` matches the 2-cycle rate, so each new calculation uses the **previous valid result**.
- Moving the MUX to `@2` is only **retiming**. It gives the logic more time but gives the same results.
- The diagram shows the `|calc` pipeline with several stages and the feedback going back from the later stage.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 9 – Error-flag pipeline (`|comp`)

### Task
<p align="center"><img src="Pipeline%20logic/Lab3_ques_pipeline.png" alt="Error pipeline question" width="450"></p>

**What we are doing**
- Build a pipeline `|comp` that **ORs (`||`) together several error conditions** that happen at different points of a computation.
- Error conditions (red circles) are left **unassigned**; Makerchip then drives them with random values. The ORs (blue circles) are the signals we write.

| Stage | Error condition (unassigned) | OR signal |
|-------|------------------------------|-----------|
| `@1` | `$bad_input`, `$illegal_op` | `$err1` |
| `@3` | `$over_flow` | `$err2` |
| `@6` | `$div_by_zero` | `$err3` |

```tlv
|comp
   @1
      $err1 = $bad_input || $illegal_op;
   @3
      $err2 = $over_flow || >>2$err1;
   @6
      $err3 = $div_by_zero || >>3$err2;
```
This code is written from the slide diagram (no solution screenshot was attached), so test it in Makerchip.

**Analysis**
- Each OR also takes the error from the earlier stage, so an error found early **travels down the pipeline** with the data and is still visible at `@6`.
- Stages `@2`, `@4` and `@5` hold no logic. The flip-flops there are created automatically to carry `$err1` and `$err2` forward, which is what "timing-abstract" means.
- The `>>2` and `>>3` show how many stages the earlier error must be carried (`@1 → @3` = 2, `@3 → @6` = 3).
- `$err3` is the final "something went wrong" flag for the whole computation.

---

# Part 4 – Validity, Memory and Hierarchy

## Theory: validity and clock gating

**Validity** means marking when a piece of logic actually has meaningful data. In TL-Verilog we write a `$valid` signal and then use it as a **when-condition** (`?$valid`) in front of the logic that depends on it.

```tlv
|calc
   @1
      $valid = ...;
   ?$valid
      @1
         $aa_sq[31:0] = $aa * $aa;
         $bb_sq[31:0] = $bb * $bb;
      @2
         $cc_sq[31:0] = $aa_sq + $bb_sq;
      @3
         $cc[31:0] = sqrt($cc_sq);
```
Validity gives:
- **Easier debug:** in the waveform, signals only show values in the cycles where they are valid; other cycles are blank/dim.
- **Cleaner design:** no need for extra "zero the output" logic.
- **Better error checking:** using a signal outside its valid cycle can be caught.
- **Automated clock gating.**

**Clock gating:** clock signals go to *every* flip-flop and toggle twice per cycle, which **consumes power**. Clock gating stops the clock (or uses an enable) for flip-flops that have nothing valid to store. TL-Verilog can produce this **fine-grained gating** automatically from `?$valid`.

Both theory slides together:

<p align="center"><img src="Validity/photo-collage.png%20%281%29.png" alt="Validity and clock gating collage" width="600"></p>

---

## Exercise 10 – 2-Cycle Calculator with Validity

### Task
<p align="center"><img src="Validity/lab3_ques_cycle_calculato_validity.png" alt="2-cycle calculator with validity question" width="450"></p>

**What we are doing**
1. Create `$valid_or_reset = $valid || $reset;` and use it as the **when-condition** for the calculation, **instead of zeroing `$out`** with a MUX (the red cross on the slide removes the old "force 0" gate from Exercise 8).
2. Verify the behaviour in the waveform.

```tlv
|calc
   @1
      $valid_or_reset = $valid || $reset;

   ?$valid_or_reset
      @1
         $reset = *reset;
         $val1[31:0] = >>2$out;
         $val2[31:0] = $rand2[3:0];
         $op[1:0]    = $rand3[1:0];

         $sum[31:0]  = $val1 + $val2;
         $diff[31:0] = $val1 - $val2;
         $prod[31:0] = $val1 * $val2;
         $quot[31:0] = $val1 / $val2;
      @2
         $out[31:0] =
            ($op == 2'b00) ? $sum  :
            ($op == 2'b01) ? $diff :
            ($op == 2'b10) ? $prod :
            ($op == 2'b11) ? $quot : 32'b0;
```
The lines above line 14 (the single-bit counter and `$valid`) are not visible in the screenshot. They are the same as in Exercise 8.

<p align="center"><img src="Validity/lab3_soln_cycle_calculato_validity.png" alt="2-cycle calculator with validity output" width="450"></p>

**Output analysis**
- `@1$valid` toggles every other cycle (from the 1-bit counter), and `@1$valid_or_reset` is high on the same cycles (plus during reset).
- In the waveform, the calculation signals (`@1$sum`, `@1$diff`, `@1$prod`, `@1$quot`, `@2$out`) show **bright, valid values only in the valid cycles**; in the other cycles they are dim/unchanged. In Exercise 8, those cycles showed `0000_0000`.
- Because `$out` is not forced to zero, **the logic that built the zeroing gate is gone**. The when-condition replaces it, so the design is simpler.
- The diagram shows the `|calc` pipeline with stages `@1`, `@2` and a small `@3` block, and a `$valid_or_reset` node feeding the calculation.
- Log shows the simulation passing.

---

## Exercise 11 – Calculator with Single-Value Memory

### Task
<p align="center"><img src="Validity/lab3_ques_single_memory_calculator.png" alt="Single-value memory calculator question" width="450"></p>

**Idea:** Real calculators have **"mem"** (store a value) and **"recall"** (read it back). The slide asks us to:
1. Extend `$op` to **3 bits**.
2. Add a **memory MUX** (`$mem`).
3. Select the **recall** value in the output MUX.
4. Verify behaviour in the waveform.

```tlv
?$valid_or_reset
   @1
      $reset = *reset;
      $val1[31:0] = >>2$out;
      $val2[31:0] = $rand2[3:0];
      $op[2:0]    = $rand3[2:0];

      $sum[31:0]  = $val1 + $val2;
      $diff[31:0] = $val1 - $val2;
      $prod[31:0] = $val1 * $val2;
      $quot[31:0] = $val1 / $val2;

   @2
      // Memory MUX: store val1 for "mem" operation, otherwise retain previous memory
      $mem[31:0] = ($op == 3'b101) ? $val1 : >>2$mem;

      // Output MUX
      $out[31:0] =
         ($op == 3'b000) ? $sum  :
         ($op == 3'b001) ? $diff :
         ($op == 3'b010) ? $prod :
         ($op == 3'b011) ? $quot :
         ($op == 3'b100) ? >>2$mem :
                           32'b0;
```
The `$mem` line is cut off at the end of the screenshot. I wrote `>>2$mem` as the "retain" value from the slide, so check it against your file.

<p align="center"><img src="Validity/lab3_ans_single_memory_calculator.png" alt="Single-value memory calculator output" width="450"></p>

**Output analysis**
- `$op` is now 3 bits, so it takes values `0–7`:

| `$op` | Action |
|-------|--------|
| 0 | add |
| 1 | subtract |
| 2 | multiply |
| 3 | divide |
| 4 | **recall** (output = stored memory) |
| 5 | **mem** (store `$val1` into `$mem`) |
| 6, 7 | not used, so `$out = 32'b0` |

- `$mem` is a **state** that keeps its value (fed back with `>>2`, because the calculator works every other cycle). It changes only on the cycles where `$op = 5`; in all other cycles it just holds. In the waveform it stays `0000_0000` for long stretches.
- On `$op = 4` the output simply copies `$mem`. This is the recall path (the red wire on the slide).
- The diagram now has more stages (`@1`, `@2`, `@3`, `@4`) because of the memory and extra feedback.
- Large values like `5555_554f` in `$quot` appear because `$val1` is the previous 32-bit result (it can be a big or "negative" number), divided by a small `$val2`.
- This version has no divide-by-zero guard like Exercise 4. When `$val2 = 0` the division is not meaningful, so it is a good idea to add `($val2 != 0) ? ... : 0` back.
- Log shows `Simulation PASSED!!!`.

---

## Exercise 12 – Behavioral Hierarchy (Hierarchy Tutorial)

### Task
<p align="center"><img src="Hearchical/Lab3_ques_hierarchy.png" alt="Hierarchy tutorial" width="450"></p>

**Idea:** In the Pythagorean pipeline, the two inputs `$aa` and `$bb` do the same kind of work. Instead of writing the logic twice, we use **behavioral hierarchy**: `/coord[1:0]` makes **two copies** of the same logic, indexed 0 and 1.
- `$aa` becomes `/coord[0]$value`
- `$bb` becomes `/coord[1]$value`

```tlv
|calc

   // DUT
   /coord[1:0]
      @1
         $sq[9:0] = $value[3:0] ** 2;
   @2
      $cc_sq[10:0] = /coord[0]$sq + /coord[1]$sq;
   @3
      $cc[4:0] = sqrt($cc_sq);

   // Print
   @3
      \SV_plus
         always_ff @(posedge clk) begin
            \$display("sqrt((%d ^ 2) + (%d ^ 2)) = %d", /coord[0]$value, /coord[1]$value, $cc);
         end
```
The `$display` line is cut off in the screenshot, so its arguments are written from the format string.

**What we are doing / analysis**
- `/coord[1:0]` is a **replicated scope**: the code inside it (`$sq = $value ** 2`) is written once but built twice.
- The values from each copy are used with the index, for example `/coord[0]$sq + /coord[1]$sq`.
- `$value` is not assigned, so Makerchip gives it random values (shown as `rand` in Figure 1 of the tutorial).
- The stages are the same as the earlier pipeline: square in `@1`, add in `@2`, square root in `@3`. The "print" at `@3` shows the result in the log (`sqrt((a ^ 2) + (b ^ 2)) = c`).
- Hierarchy can also be used **without indices** (`/hier`) just to give a **named scope** to related logic.
- The tutorial heading is "3D Distance Calculation". The same idea extends to three coordinates by using `/coord[2:0]` and adding a third `$sq` term. This screenshot shows the 2-coordinate base version.
- No output screenshot was attached for this exercise.

---

## Summary of learning

- Combinational circuits in TL-Verilog are just assignments; no declarations or clocks needed.
- `!`, `&&`, `||`, `^` give the basic gates.
- Vectors like `[4:0]` let arithmetic work as binary numbers, and extra width holds the carry.
- The `? :` operator is a MUX; chaining it builds bigger MUXes (4:1).
- Reading the **Diagram** and **Waveform** together is the fastest way to verify that the circuit is what you intended.
- Negative results and divide-by-zero need care in hardware (two's complement, guard conditions).
- Sequential logic = combinational logic + **flip-flops** driven by a clock. `>>1$sig` gives the value from the previous cycle.
- A **reset** MUX (`$reset ? init : next`) puts the circuit into a known state.
- Counter, Fibonacci and the calculator with memory all use the same pattern: **feedback from a flip-flop → logic → back to the flip-flop**.
- Mistakes like a stored `0` staying stuck under multiply/divide only show up when you look at the waveform over time.
- A **pipeline** splits work into stages (`@1`, `@2`, ...). Flip-flops are implied from the stage numbers, so TL-Verilog needs far less code than SystemVerilog (~3.5×).
- **Retiming** (changing stage numbers) changes timing only, not behaviour. More stages allow a higher clock frequency.
- `>>N$signal` reads a value from N cycles back; it is used for feedback and for carrying signals across stages.
- A single-bit counter plus `$valid` lets a circuit work every other cycle (2-cycle calculator).
- Naming style matters: `$lower_case` = pipe signal, `$CamelCase` = state signal, `$UPPER_CASE` = keyword.
- **Validity** (`$valid` + `?$valid`) marks the cycles with real data. It replaces "force to zero" logic, helps debug, and enables automatic **clock gating** to save power.
- A **memory** is a state signal that holds its value and loads only on a "store" operation (`$op == 5`); "recall" reads it back through the output MUX.
- **Behavioral hierarchy** (`/coord[1:0]`) replicates identical logic without copy-paste.
- Unused op codes should have a safe default (`32'b0`), and divide-by-zero should be guarded.

## How to run

1. Open [makerchip.com](https://makerchip.com) and start a new project from the **Default Template**.
2. Paste the code of an exercise inside the `\TLV` section (keep 3-space indentation, no tabs).
3. Click **E → Compile**.
4. Check the **Diagram**, **Waveform** and **Log** (`Simulation PASSED!!!`).

*Course material: Redwood EDA.*
