\m4_TLV_version 1d: tl-x.org
\SV
   // This code can be found in: https://github.com/stevehoover/RISC-V_MYTH_Workshop
   
   m4_include_lib(['https://raw.githubusercontent.com/BalaDhinesh/RISC-V_MYTH_Workshop/master/tlv_lib/risc-v_shell_lib.tlv'])

\SV
   m4_makerchip_module   // (Expanded in Nav-TLV pane.)
\TLV

   // /====================\
   // | Sum 1 to 9 Program |
   // \====================/
   //
   // Regs:
   //  r10 (a0): In: 0, Out: final sum
   //  r12 (a2): 10
   //  r13 (a3): 1..10
   //  r14 (a4): Sum
   //  r15 (a5): loaded copy of the result
   // 
   m4_asm(ADD, r10, r0, r0)             // Initialize r10 (a0) to 0.
   // Function:
   m4_asm(ADD, r14, r10, r0)            // Initialize sum register a4 with 0x0
   m4_asm(ADDI, r12, r10, 1010)         // Store count of 10 in register a2.
   m4_asm(ADD, r13, r10, r0)            // Initialize intermediate sum register a3 with 0
   // Loop:
   m4_asm(ADD, r14, r13, r14)           // Incremental addition
   m4_asm(ADDI, r13, r13, 1)            // Increment intermediate register by 1
   m4_asm(BLT, r13, r12, 1111111111000) // If a3 < a2, branch back to <loop>
   m4_asm(ADD, r10, r14, r0)            // Store final result to register a0
   m4_asm(SW, r0, r10, 100)             // Lab 2: store r10 at address 4
   m4_asm(LW, r15, r0, 100)             // Lab 2: load it back into r15
   // Optional (Lab 3 test): done, jump to itself forever
   // m4_asm(JAL, r7, 00000000000000000000)
   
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

         //  a jump is JAL or JALR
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

         // Lab 3 step 2: JALR target = src1 + imm
         $jalr_tgt_pc[31:0] = $src1_value + $imm;

         //=============================
         // Intermediate results
         //=============================
         $sltu_rslt[31:0]  = {31'b0, $src1_value < $src2_value};
         $sltiu_rslt[31:0] = {31'b0, $src1_value < $imm};

         $sext_src1[63:0]  = { {32{$src1_value[31]}}, $src1_value };
         $sra_rslt[63:0]   = $sext_src1 >> $src2_value[4:0];
         $srai_rslt[63:0]  = $sext_src1 >> $imm[4:0];

         //=============================
         // Complete ALU (loads/stores compute their address like ADDI)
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
         // Register file write:
         //  - normal instructions write their $result
         //  - a load writes its data 2 slots later (>>2), in the free shadow slot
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
         // Data memory (16 words): address bits [5:2], only when valid
         //=============================
         $dmem_wr_en = $valid && $is_s_instr;
         $dmem_addr[3:0] = $result[5:2];
         $dmem_wr_data[31:0] = $src2_value;
         $dmem_rd_en = $valid && $is_load;

      @5
         $ld_data[31:0] = $dmem_rd_data;

   // Testbench: Lab 2, look in x15 (the value loaded back from memory)
   *passed = |cpu/xreg[15]>>5$value == (1+2+3+4+5+6+7+8+9);
   *failed = 1'b0;

   |cpu
      m4+imem(@1)
      m4+rf(@2, @3)
      m4+dmem(@4)

   m4+cpu_viz(@4)
\SV
   endmodule