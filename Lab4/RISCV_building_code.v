\m4_TLV_version 1d: tl-x.org
\SV
   // This code can be found in: https://github.com/stevehoover/RISC-V_MYTH_Workshop
   
   m4_include_lib(['https://raw.githubusercontent.com/BalaDhinesh/RISC-V_MYTH_Workshop/master/tlv_lib/risc-v_shell_lib.tlv'])

\SV
   m4_makerchip_module   // (Expanded in Nav-TLV pane.)
\TLV

   // /=============================\
   // | SLT vs SLTU demo program    |
   // \=============================/
   //
   // Test 1: 0xFFFFFFFF vs 1      -> SLT = 1, SLTU = 0   (r3, r4)
   // Test 2: 0x80000000 vs 0      -> SLT = 1, SLTU = 0   (r6, r7)
   // Test 3: 5 vs 5               -> SLT = 0, SLTU = 0   (r9, r10)
   //
   // Test 1
   m4_asm(ADDI, r1, r0, 111111111111)      // r1 = 0xFFFFFFFF  (-1 signed / 4294967295 unsigned)
   m4_asm(ADDI, r2, r0, 1)                 // r2 = 1
   m4_asm(SLT,  r3, r1, r2)                // expect 1
   m4_asm(SLTU, r4, r1, r2)                // expect 0
   // Test 2
   m4_asm(LUI,  r5, 10000000000000000000)  // r5 = 0x80000000  (-2147483648 signed / 2147483648 unsigned)
   m4_asm(SLT,  r6, r5, r0)                // expect 1
   m4_asm(SLTU, r7, r5, r0)                // expect 0
   // Test 3
   m4_asm(ADDI, r8, r0, 101)               // r8 = 5
   m4_asm(SLT,  r9,  r8, r8)               // expect 0
   m4_asm(SLTU, r10, r8, r8)               // expect 0

   m4_define_hier(['M4_IMEM'], M4_NUM_INSTRS)

   |cpu

      @0
         $reset = *reset;

         // PC: branch / JAL redirect, load redirect, JALR redirect (all 3 slots ago),
         // otherwise increment every cycle
         $pc[31:0] = >>1$reset          ? 32'd0 :
                     >>3$valid_taken_br ? >>3$br_tgt_pc :
                     >>3$valid_jal      ? >>3$br_tgt_pc :
                     >>3$valid_load     ? >>3$inc_pc :
                     >>3$valid_jalr     ? >>3$jalr_tgt_pc :
                                          >>1$inc_pc;

      @1
         $inc_pc[31:0] = $pc + 32'd4;

         // Instruction memory
         $imem_rd_en = !$reset;
         $imem_rd_addr[M4_IMEM_INDEX_CNT-1:0] = $pc[M4_IMEM_INDEX_CNT+1:2];
         $instr[31:0] = $imem_rd_data[31:0];

         //=============================
         // Instruction type decode
         //=============================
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

         //=============================
         // Immediate decode
         //=============================
         $imm[31:0] =
              $is_i_instr ? { {20{$instr[31]}}, $instr[31:20] } :
              $is_s_instr ? { {20{$instr[31]}}, $instr[31:25], $instr[11:7] } :
              $is_b_instr ? { {19{$instr[31]}}, $instr[31], $instr[7], $instr[30:25], $instr[11:8], 1'b0 } :
              $is_u_instr ? { $instr[31:12], 12'b0 } :
              $is_j_instr ? { {11{$instr[31]}}, $instr[31], $instr[19:12], $instr[20], $instr[30:21], 1'b0 } :
                            32'b0;

         //=============================
         // Field decode
         //=============================
         $funct7[6:0] = $instr[31:25];

         $rs1_valid = $is_r_instr || $is_i_instr || $is_s_instr || $is_b_instr;
         $rs2_valid = $is_r_instr || $is_s_instr || $is_b_instr;

         ?$rs2_valid
            $rs2[4:0] = $instr[24:20];

         $rs1[4:0]    = $instr[19:15];
         $funct3[2:0] = $instr[14:12];
         $rd[4:0]     = $instr[11:7];
         $opcode[6:0] = $instr[6:0];

         $dec_bits[10:0] = {$funct7[5], $funct3, $opcode};

         //=============================
         // Complete RV32I instruction decode
         //=============================
         $is_lui   = ($dec_bits ==? 11'bx_xxx_0110111);
         $is_auipc = ($dec_bits ==? 11'bx_xxx_0010111);
         $is_jal   = ($dec_bits ==? 11'bx_xxx_1101111);
         $is_jalr  = ($dec_bits ==? 11'bx_000_1100111);

         $is_beq  = ($dec_bits ==? 11'bx_000_1100011);
         $is_bne  = ($dec_bits ==? 11'bx_001_1100011);
         $is_blt  = ($dec_bits ==? 11'bx_100_1100011);
         $is_bge  = ($dec_bits ==? 11'bx_101_1100011);
         $is_bltu = ($dec_bits ==? 11'bx_110_1100011);
         $is_bgeu = ($dec_bits ==? 11'bx_111_1100011);

         // Loads: all treated the same, decoded from opcode only
         $is_load = ($opcode == 7'b0000011);

         $is_sb = ($dec_bits ==? 11'bx_000_0100011);
         $is_sh = ($dec_bits ==? 11'bx_001_0100011);
         $is_sw = ($dec_bits ==? 11'bx_010_0100011);

         $is_addi  = ($dec_bits ==? 11'bx_000_0010011);
         $is_slti  = ($dec_bits ==? 11'bx_010_0010011);
         $is_sltiu = ($dec_bits ==? 11'bx_011_0010011);
         $is_xori  = ($dec_bits ==? 11'bx_100_0010011);
         $is_ori   = ($dec_bits ==? 11'bx_110_0010011);
         $is_andi  = ($dec_bits ==? 11'bx_111_0010011);
         $is_slli  = ($dec_bits ==? 11'b0_001_0010011);
         $is_srli  = ($dec_bits ==? 11'b0_101_0010011);
         $is_srai  = ($dec_bits ==? 11'b1_101_0010011);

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

         $is_jump = $is_jal || $is_jalr;

         // Loads write the RF later (when data arrives), so they are excluded here
         $rd_valid = ($is_r_instr || $is_i_instr || $is_u_instr || $is_j_instr) && !$is_load;

      @2
         //=============================
         // Register file read
         //=============================
         $rf_rd_en1 = $rs1_valid;
         $rf_rd_index1[4:0] = $rs1;
         $rf_rd_en2 = $rs2_valid;
         $rf_rd_index2[4:0] = $rs2;

         // Branch target; also the JAL target
         $br_tgt_pc[31:0] = $pc + $imm;

      @3
         //=============================
         // $valid is cleared in the shadow of a taken branch, a load, or a jump
         //=============================
         $valid = !$reset &&
                  !(>>1$valid_taken_br || >>2$valid_taken_br ||
                    >>1$valid_load     || >>2$valid_load     ||
                    >>1$valid_jump     || >>2$valid_jump);

         $valid_load = $valid && $is_load;
         $valid_jump = $valid && $is_jump;
         $valid_jal  = $valid && $is_jal;
         $valid_jalr = $valid && $is_jalr;

         // Register file bypass (forward what the previous instruction writes)
         $src1_value[31:0] =
              (>>1$rf_wr_en && (>>1$rf_wr_index == $rf_rd_index1)) ? >>1$rf_wr_data :
                                                                     $rf_rd_data1;
         $src2_value[31:0] =
              (>>1$rf_wr_en && (>>1$rf_wr_index == $rf_rd_index2)) ? >>1$rf_wr_data :
                                                                     $rf_rd_data2;

         // JALR target = src1 + imm
         $jalr_tgt_pc[31:0] = $src1_value + $imm;

         //=============================
         // Intermediate results
         //=============================
         // SLTU: plain unsigned comparison, result is 0 or 1
         $sltu_rslt[31:0]  = {31'b0, $src1_value < $src2_value};
         $sltiu_rslt[31:0] = {31'b0, $src1_value < $imm};

         $sext_src1[63:0]  = { {32{$src1_value[31]}}, $src1_value };
         $sra_rslt[63:0]   = $sext_src1 >> $src2_value[4:0];
         $srai_rslt[63:0]  = $sext_src1 >> $imm[4:0];

         //=============================
         // Complete ALU
         //   SLT : if both sign bits are equal, the unsigned result is right;
         //         if the signs differ, the negative one (sign bit = 1) is smaller,
         //         so the answer is simply src1's sign bit.
         //=============================
         $result[31:0] =
              $is_andi  ? ($src1_value & $imm) :
              $is_ori   ? ($src1_value | $imm) :
              $is_xori  ? ($src1_value ^ $imm) :
              $is_addi  ? ($src1_value + $imm) :
              $is_slli  ? ($src1_value << $imm[5:0]) :
              $is_srli  ? ($src1_value >> $imm[5:0]) :
              $is_and   ? ($src1_value & $src2_value) :
              $is_or    ? ($src1_value | $src2_value) :
              $is_xor   ? ($src1_value ^ $src2_value) :
              $is_add   ? ($src1_value + $src2_value) :
              $is_sub   ? ($src1_value - $src2_value) :
              $is_sll   ? ($src1_value << $src2_value[4:0]) :
              $is_srl   ? ($src1_value >> $src2_value[4:0]) :
              $is_sltu  ? $sltu_rslt :
              $is_sltiu ? $sltiu_rslt :
              $is_lui   ? ({$imm[31:12], 12'b0}) :
              $is_auipc ? ($pc + $imm) :
              $is_jal   ? ($pc + 32'd4) :
              $is_jalr  ? ($pc + 32'd4) :
              $is_srai  ? $srai_rslt[31:0] :
              $is_slt   ? (($src1_value[31] == $src2_value[31]) ? $sltu_rslt :
                                                                  {31'b0, $src1_value[31]}) :
              $is_slti  ? (($src1_value[31] == $imm[31]) ? $sltiu_rslt :
                                                           {31'b0, $src1_value[31]}) :
              $is_sra   ? $sra_rslt[31:0] :
              ($is_load || $is_s_instr) ? ($src1_value + $imm) :
                          32'b0;

         //=============================
         // DEMO SIGNALS (all in @3 so they line up in the waveform)
         // The SAME 32 bits, shown three ways:
         //   *_hex       -> set the waveform radix to Hex
         //   *_unsigned  -> set the waveform radix to Decimal
         //   *_neg + *_magnitude -> signed reading: neg=1 means "minus magnitude"
         //=============================
         $demo_is_slt  = $valid && $is_slt;
         $demo_is_sltu = $valid && $is_sltu;

         $demo_a_hex[31:0]       = $src1_value;
         $demo_a_unsigned[31:0]  = $src1_value;
         $demo_a_neg             = $src1_value[31];
         $demo_a_magnitude[31:0] = $src1_value[31] ? (~$src1_value + 32'd1) : $src1_value;

         $demo_b_hex[31:0]       = $src2_value;
         $demo_b_unsigned[31:0]  = $src2_value;
         $demo_b_neg             = $src2_value[31];
         $demo_b_magnitude[31:0] = $src2_value[31] ? (~$src2_value + 32'd1) : $src2_value;

         $demo_result[31:0]      = $result;

         `BOGUS_USE($demo_is_slt $demo_is_sltu $demo_result)
         `BOGUS_USE($demo_a_hex $demo_a_unsigned $demo_a_neg $demo_a_magnitude)
         `BOGUS_USE($demo_b_hex $demo_b_unsigned $demo_b_neg $demo_b_magnitude)

         //=============================
         // Register file write
         //=============================
         $rf_wr_en = !$reset &&
                     (($valid && $rd_valid && ($rd != 5'd0)) ||
                      (>>2$valid_load && (>>2$rd != 5'd0)));
         $rf_wr_index[4:0] = >>2$valid_load ? >>2$rd : $rd;
         $rf_wr_data[31:0] = >>2$valid_load ? >>2$ld_data : $result;

         // Branches
         $taken_br =
              $is_beq  ? ($src1_value == $src2_value) :
              $is_bne  ? ($src1_value != $src2_value) :
              $is_blt  ? (($src1_value < $src2_value) ^ ($src1_value[31] != $src2_value[31])) :
              $is_bge  ? (($src1_value >= $src2_value) ^ ($src1_value[31] != $src2_value[31])) :
              $is_bltu ? ($src1_value < $src2_value) :
              $is_bgeu ? ($src1_value >= $src2_value) :
                         1'b0;

         $valid_taken_br = $valid && $taken_br;

         `BOGUS_USE($funct3 $funct7 $rs1 $rs2 $dec_bits $opcode)
         `BOGUS_USE($is_sb $is_sh $is_sw)

      @4
         //=============================
         // Data memory (16 words)
         //=============================
         $dmem_wr_en = $valid && $is_s_instr;
         $dmem_addr[3:0] = $result[5:2];
         $dmem_wr_data[31:0] = $src2_value;
         $dmem_rd_en = $valid && $is_load;

      @5
         $ld_data[31:0] = $dmem_rd_data;

   // Testbench: all six results must match the task's expected values
   //   r3 = 1, r4 = 0   (0xFFFFFFFF vs 1)
   //   r6 = 1, r7 = 0   (0x80000000 vs 0)
   //   r9 = 0, r10 = 0  (5 vs 5)
   *passed = (|cpu/xreg[3]>>5$value  == 32'd1) &&
             (|cpu/xreg[4]>>5$value  == 32'd0) &&
             (|cpu/xreg[6]>>5$value  == 32'd1) &&
             (|cpu/xreg[7]>>5$value  == 32'd0) &&
             (|cpu/xreg[9]>>5$value  == 32'd0) &&
             (|cpu/xreg[10]>>5$value == 32'd0);
   *failed = 1'b0;

   |cpu
      m4+imem(@1)
      m4+rf(@2, @3)
      m4+dmem(@4)

   m4+cpu_viz(@4)
\SV
   endmodule