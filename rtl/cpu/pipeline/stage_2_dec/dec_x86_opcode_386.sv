// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : dec_x86_opcode_386.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction-class decode table for the 80386 32-bit instruction extensions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_BSF, o_opcode_x86_BSR,
//  o_opcode_x86_BT_reg_mem_with_imm, o_opcode_x86_BT_reg_mem_with_reg,
//  o_opcode_x86_BTC_reg_mem_with_imm, o_opcode_x86_BTC_reg_mem_with_reg,
//  o_opcode_x86_BTR_reg_mem_with_imm, among others.
//
//  Continuous assignments include o_opcode_x86_CDQ = (i_instruction[0][7: 0]
//  == 8'b1001_1001); o_opcode_x86_CWDE = (i_instruction[0][7: 0] ==
//  8'b1001_1000); o_opcode_x86_IMUL_reg_with_reg_mem = is_0f_opcode &
//  instr_b1_eq_af; o_opcode_x86_BSF = is_0f_opcode & instr_b1_eq_bc;
//  o_opcode_x86_BSR = is_0f_opcode & instr_b1_eq_bd.
// ============================================================================

module dec_x86_opcode_386 (
    output logic              o_opcode_x86_BSF,                    // bit_scan_forward
    output logic              o_opcode_x86_BSR,                    // bit_scan_reverse
    output logic              o_opcode_x86_BT_reg_mem_with_imm, // Opcode x86 bt register memory with immediate
    output logic              o_opcode_x86_BT_reg_mem_with_reg, // Opcode x86 bt register memory with register
    output logic              o_opcode_x86_BTC_reg_mem_with_imm, // Opcode x86 btc register memory with immediate
    output logic              o_opcode_x86_BTC_reg_mem_with_reg, // Opcode x86 btc register memory with register
    output logic              o_opcode_x86_BTR_reg_mem_with_imm, // Opcode x86 btr register memory with immediate
    output logic              o_opcode_x86_BTR_reg_mem_with_reg, // Opcode x86 btr register memory with register
    output logic              o_opcode_x86_BTS_reg_mem_with_imm, // Opcode x86 bts register memory with immediate
    output logic              o_opcode_x86_BTS_reg_mem_with_reg, // Opcode x86 bts register memory with register
    output logic              o_opcode_x86_CDQ,                    // convert_double_word_to_quad_word
    output logic              o_opcode_x86_CWDE,                   // convert_word_to_double
    output logic              o_opcode_x86_Jcc_near,               // jump_if_cond_is_met
    output logic              o_opcode_x86_LFS,                    // load_pointer_to_FS
    output logic              o_opcode_x86_LGS,                    // load_pointer_to_GS
    output logic              o_opcode_x86_LSS,                    // load_pointer_to_SS
    output logic              o_opcode_x86_MOVSX_reg_mem_to_reg,   // move_with_sign_extend
    output logic              o_opcode_x86_MOVZX_reg_mem_to_reg,   // move_with_zero_extend
    output logic              o_opcode_x86_MOV_CR_from_reg, // Opcode x86 mov control register from register
    output logic              o_opcode_x86_MOV_reg_from_CR, // Opcode x86 mov register from control register
    output logic              o_opcode_x86_MOV_DR_from_reg, // Opcode x86 mov debug register from register
    output logic              o_opcode_x86_MOV_reg_from_DR, // Opcode x86 mov register from debug register
    output logic              o_opcode_x86_MOV_TR_from_reg, // Opcode x86 mov tr from register
    output logic              o_opcode_x86_MOV_reg_from_TR, // Opcode x86 mov register from tr
    output logic              o_opcode_x86_POP_sreg_3, // Opcode x86 pop segment register 3
    output logic              o_opcode_x86_PUSH_sreg_3, // Opcode x86 push segment register 3
    output logic              o_opcode_x86_SETcc,                  // byte_set_on_condition
    output logic              o_opcode_x86_SHLD_reg_mem_by_imm, // Opcode x86 shld register memory by immediate
    output logic              o_opcode_x86_SHLD_reg_mem_by_CL, // Opcode x86 shld register memory by count low
    output logic              o_opcode_x86_SHRD_reg_mem_by_imm, // Opcode x86 shrd register memory by immediate
    output logic              o_opcode_x86_SHRD_reg_mem_by_CL, // Opcode x86 shrd register memory by count low
    output logic              o_opcode_x86_IMUL_reg_with_reg_mem, // Opcode x86 imul register with register memory
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // 80386 new instructions

    // Instruction field comparisons.
    wire logic instr_b1_eq_20          = (i_instruction[1][ 7: 0] == 8'b0010_0000);
    wire logic instr_b1_eq_21          = (i_instruction[1][ 7: 0] == 8'b0010_0001);
    wire logic instr_b1_eq_22          = (i_instruction[1][ 7: 0] == 8'b0010_0010);
    wire logic instr_b1_eq_23          = (i_instruction[1][ 7: 0] == 8'b0010_0011);
    wire logic instr_b1_eq_24          = (i_instruction[1][ 7: 0] == 8'b0010_0100);
    wire logic instr_b1_eq_26          = (i_instruction[1][ 7: 0] == 8'b0010_0110);
    wire logic instr_b1_eq_a3          = (i_instruction[1][ 7: 0] == 8'b1010_0011);
    wire logic instr_b1_eq_a4          = (i_instruction[1][ 7: 0] == 8'b1010_0100);
    wire logic instr_b1_eq_a5          = (i_instruction[1][ 7: 0] == 8'b1010_0101);
    wire logic instr_b1_eq_ab          = (i_instruction[1][ 7: 0] == 8'b1010_1011);
    wire logic instr_b1_eq_ac          = (i_instruction[1][ 7: 0] == 8'b1010_1100);
    wire logic instr_b1_eq_ad          = (i_instruction[1][ 7: 0] == 8'b1010_1101);
    wire logic instr_b1_eq_af          = (i_instruction[1][ 7: 0] == 8'b1010_1111);
    wire logic instr_b1_eq_b2          = (i_instruction[1][ 7: 0] == 8'b1011_0010);
    wire logic instr_b1_eq_b3          = (i_instruction[1][ 7: 0] == 8'b1011_0011);
    wire logic instr_b1_eq_b4          = (i_instruction[1][ 7: 0] == 8'b1011_0100);
    wire logic instr_b1_eq_b5          = (i_instruction[1][ 7: 0] == 8'b1011_0101);
    wire logic instr_b1_eq_ba          = (i_instruction[1][ 7: 0] == 8'b1011_1010);
    wire logic instr_b1_eq_bb          = (i_instruction[1][ 7: 0] == 8'b1011_1011);
    wire logic instr_b1_eq_bc          = (i_instruction[1][ 7: 0] == 8'b1011_1100);
    wire logic instr_b1_eq_bd          = (i_instruction[1][ 7: 0] == 8'b1011_1101);
    wire logic instr_b1_bits_2_0_eq_0  = (i_instruction[1][ 2: 0] == 3'b000);
    wire logic instr_b1_bits_2_0_eq_1  = (i_instruction[1][ 2: 0] == 3'b001);
    wire logic instr_b1_bits_5_4_eq_2  = (i_instruction[1][ 5: 4] == 2'b10);
    wire logic instr_b1_bits_7_1_eq_5b = (i_instruction[1][ 7: 1] == 7'b1011_011);
    wire logic instr_b1_bits_7_1_eq_5f = (i_instruction[1][ 7: 1] == 7'b1011_111);
    wire logic instr_b1_bits_7_4_eq_8  = (i_instruction[1][ 7: 4] == 4'b1000);
    wire logic instr_b1_bits_7_4_eq_9  = (i_instruction[1][ 7: 4] == 4'b1001);
    wire logic instr_b1_bits_7_6_eq_2  = (i_instruction[1][ 7: 6] == 2'b10);
    wire logic instr_b2_bits_5_3_eq_0  = (i_instruction[2][ 5: 3] == 3'b000);
    wire logic instr_b2_bits_5_3_eq_4  = (i_instruction[2][ 5: 3] == 3'b100);
    wire logic instr_b2_bits_5_3_eq_5  = (i_instruction[2][ 5: 3] == 3'b101);
    wire logic instr_b2_bits_5_3_eq_6  = (i_instruction[2][ 5: 3] == 3'b110);
    wire logic instr_b2_bits_5_3_eq_7  = (i_instruction[2][ 5: 3] == 3'b111);

    // Shared two-byte escape / 0F BA bit-test group predicate.
    wire logic is_0f_opcode   = (i_instruction[0][ 7: 0] == 8'b0000_1111);
    wire logic is_0fba_opcode = is_0f_opcode & instr_b1_eq_ba;

    // ============================================================
    // Integer arithmetic and adjustment
    // ============================================================
    assign o_opcode_x86_CDQ                   = (i_instruction[0][7: 0] == 8'b1001_1001); // convert_double_word_to_quad_word
    assign o_opcode_x86_CWDE                  = (i_instruction[0][7: 0] == 8'b1001_1000); // convert_word_to_double
    assign o_opcode_x86_IMUL_reg_with_reg_mem = is_0f_opcode & instr_b1_eq_af;

    // ============================================================
    // Bitwise and bit manipulation
    // ============================================================
    assign o_opcode_x86_BSF                  = is_0f_opcode & instr_b1_eq_bc; // bit_scan_forward
    assign o_opcode_x86_BSR                  = is_0f_opcode & instr_b1_eq_bd; // bit_scan_reverse
    assign o_opcode_x86_BT_reg_mem_with_imm  = is_0fba_opcode & instr_b2_bits_5_3_eq_4;
    assign o_opcode_x86_BT_reg_mem_with_reg  = is_0f_opcode   & instr_b1_eq_a3;
    assign o_opcode_x86_BTC_reg_mem_with_imm = is_0fba_opcode & instr_b2_bits_5_3_eq_7;
    assign o_opcode_x86_BTC_reg_mem_with_reg = is_0f_opcode   & instr_b1_eq_bb;
    assign o_opcode_x86_BTR_reg_mem_with_imm = is_0fba_opcode & instr_b2_bits_5_3_eq_6;
    assign o_opcode_x86_BTR_reg_mem_with_reg = is_0f_opcode   & instr_b1_eq_b3;
    assign o_opcode_x86_BTS_reg_mem_with_imm = is_0fba_opcode & instr_b2_bits_5_3_eq_5;
    assign o_opcode_x86_BTS_reg_mem_with_reg = is_0f_opcode   & instr_b1_eq_ab;

    // ============================================================
    // Shift and rotate
    // ============================================================
    assign o_opcode_x86_SHLD_reg_mem_by_imm = is_0f_opcode & instr_b1_eq_a4;
    assign o_opcode_x86_SHLD_reg_mem_by_CL  = is_0f_opcode & instr_b1_eq_a5;
    assign o_opcode_x86_SHRD_reg_mem_by_imm = is_0f_opcode & instr_b1_eq_ac;
    assign o_opcode_x86_SHRD_reg_mem_by_CL  = is_0f_opcode & instr_b1_eq_ad;

    // ============================================================
    // Data transfer and conversion
    // ============================================================
    assign o_opcode_x86_LFS = is_0f_opcode & instr_b1_eq_b4; // load_pointer_to_FS
    assign o_opcode_x86_LGS = is_0f_opcode & instr_b1_eq_b5; // load_pointer_to_GS
    assign o_opcode_x86_LSS = is_0f_opcode & instr_b1_eq_b2; // load_pointer_to_SS
    // Distinguish 0F B6 (byte→r32) vs 0F B7 (word→r32) via instruction[1][0] for EXU.
    assign o_opcode_x86_MOVSX_reg_mem_to_reg = is_0f_opcode & instr_b1_bits_7_1_eq_5f; // move_with_sign_extend
    assign o_opcode_x86_MOVZX_reg_mem_to_reg = is_0f_opcode & instr_b1_bits_7_1_eq_5b; // move_with_zero_extend
    assign o_opcode_x86_SETcc                = is_0f_opcode & instr_b1_bits_7_4_eq_9 & instr_b2_bits_5_3_eq_0; // byte_set_on_condition

    // ============================================================
    // Stack operations
    // ============================================================
    assign o_opcode_x86_POP_sreg_3  = is_0f_opcode & instr_b1_bits_7_6_eq_2 & instr_b1_bits_5_4_eq_2 & instr_b1_bits_2_0_eq_1;
    assign o_opcode_x86_PUSH_sreg_3 = is_0f_opcode & instr_b1_bits_7_6_eq_2 & instr_b1_bits_5_4_eq_2 & instr_b1_bits_2_0_eq_0;

    // ============================================================
    // Control transfer and interrupts
    // ============================================================
    assign o_opcode_x86_Jcc_near = is_0f_opcode & instr_b1_bits_7_4_eq_8; // jump_if_cond_is_met

    // ============================================================
    // System register transfers
    // ============================================================
    assign o_opcode_x86_MOV_CR_from_reg = is_0f_opcode & instr_b1_eq_22;
    assign o_opcode_x86_MOV_reg_from_CR = is_0f_opcode & instr_b1_eq_20;
    assign o_opcode_x86_MOV_DR_from_reg = is_0f_opcode & instr_b1_eq_23;
    assign o_opcode_x86_MOV_reg_from_DR = is_0f_opcode & instr_b1_eq_21;
    assign o_opcode_x86_MOV_TR_from_reg = is_0f_opcode & instr_b1_eq_26;
    assign o_opcode_x86_MOV_reg_from_TR = is_0f_opcode & instr_b1_eq_24;

endmodule
