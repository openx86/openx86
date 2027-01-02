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
//  File       : dec_x86_opcode_186.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction-class decode table for the 80186 instruction extensions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_AAA, o_opcode_x86_AAD,
//  o_opcode_x86_AAM, o_opcode_x86_AAS, o_opcode_x86_ADC_reg_to_reg_mem,
//  o_opcode_x86_ADC_reg_mem_to_reg, o_opcode_x86_ADC_imm_to_reg_mem, among
//  others.
//
//  Continuous assignments include o_opcode_x86_AAA = (i_instruction[0][ 7: 0]
//  == 8'b0011_0111); o_opcode_x86_AAD = instr_b0_eq_d5 & instr_b1_eq_0a;
//  o_opcode_x86_AAM = instr_b0_eq_d4 & instr_b1_eq_0a; o_opcode_x86_AAS =
//  (i_instruction[0][ 7: 0] == 8'b0011_1111); o_opcode_x86_ADC_reg_to_reg_mem
//  = (i_instruction[0][ 7: 1] == 7'b0001_000).
// ============================================================================

module dec_x86_opcode_186 (
    output logic              o_opcode_x86_AAA,                             // ASCII_adjust_after_add
    output logic              o_opcode_x86_AAD,                             // ASCII_AX_before_div
    output logic              o_opcode_x86_AAM,                             // ASCII_AX_after_mul
    output logic              o_opcode_x86_AAS,                             // ASCII_adjust_after_sub
    output logic              o_opcode_x86_ADC_reg_to_reg_mem, // Opcode x86 adc register to register memory
    output logic              o_opcode_x86_ADC_reg_mem_to_reg, // Opcode x86 adc register memory to register
    output logic              o_opcode_x86_ADC_imm_to_reg_mem, // Opcode x86 adc immediate to register memory
    output logic              o_opcode_x86_ADC_imm_to_acc, // Opcode x86 adc immediate to accumulator
    output logic              o_opcode_x86_ADD_reg_to_reg_mem, // Opcode x86 add register to register memory
    output logic              o_opcode_x86_ADD_reg_mem_to_reg, // Opcode x86 add register memory to register
    output logic              o_opcode_x86_ADD_imm_to_reg_mem, // Opcode x86 add immediate to register memory
    output logic              o_opcode_x86_ADD_imm_to_acc, // Opcode x86 add immediate to accumulator
    output logic              o_opcode_x86_AND_reg_to_reg_mem, // Opcode x86 and register to register memory
    output logic              o_opcode_x86_AND_reg_mem_to_reg, // Opcode x86 and register memory to register
    output logic              o_opcode_x86_AND_imm_to_reg_mem, // Opcode x86 and immediate to register memory
    output logic              o_opcode_x86_AND_imm_to_acc, // Opcode x86 and immediate to accumulator
    output logic              o_opcode_x86_BOUND,                           // check_array_against_bounds
    output logic              o_opcode_x86_CALL_in_same_segment_direct, // Opcode x86 call in same segment direct
    output logic              o_opcode_x86_CALL_in_same_segment_indirect, // Opcode x86 call in same segment indirect
    output logic              o_opcode_x86_CALL_in_other_segment_direct, // Opcode x86 call in other segment direct
    output logic              o_opcode_x86_CALL_in_other_segment_indirect, // Opcode x86 call in other segment indirect
    output logic              o_opcode_x86_CBW,                             // convert_byte_to_word
    output logic              o_opcode_x86_CLC,                             // carry
    output logic              o_opcode_x86_CLD,                             // dir
    output logic              o_opcode_x86_CLI,                             // int_en
    output logic              o_opcode_x86_CMC,                             // carry
    output logic              o_opcode_x86_CMP_mem_with_reg, // Opcode x86 cmp memory with register
    output logic              o_opcode_x86_CMP_reg_with_mem, // Opcode x86 cmp register with memory
    output logic              o_opcode_x86_CMP_imm_with_reg_mem, // Opcode x86 cmp immediate with register memory
    output logic              o_opcode_x86_CMP_imm_to_acc, // Opcode x86 cmp immediate to accumulator
    output logic              o_opcode_x86_CMPS,                            // compare_string_operands
    output logic              o_opcode_x86_CWD,                             // convert_word_to_double
    output logic              o_opcode_x86_DAA,                             // decimal_adjust_AL_after_add
    output logic              o_opcode_x86_DAS,                             // decimal_adjust_AL_after_sub
    output logic              o_opcode_x86_DEC_reg_mem, // Opcode x86 decode register memory
    output logic              o_opcode_x86_DEC_reg, // Opcode x86 decode register
    output logic              o_opcode_x86_DIV_acc_by_reg_mem, // Opcode x86 division accumulator by register memory
    output logic              o_opcode_x86_ENTER,                           // enter_procedure
    output logic              o_opcode_x86_HLT,                             // halt
    output logic              o_opcode_x86_IDIV_acc_by_reg_mem, // Opcode x86 idiv accumulator by register memory
    output logic              o_opcode_x86_IMUL_acc_with_reg_mem, // Opcode x86 imul accumulator with register memory
    output logic              o_opcode_x86_IMUL_reg_mem_with_imm_to_reg, // Opcode x86 imul register memory with immediate to register
    output logic              o_opcode_x86_IN_port_fixed, // Opcode x86 in port fixed
    output logic              o_opcode_x86_IN_port_variable, // Opcode x86 in port variable
    output logic              o_opcode_x86_INC_reg_mem, // Opcode x86 inc register memory
    output logic              o_opcode_x86_INC_reg, // Opcode x86 inc register
    output logic              o_opcode_x86_INS,                             // input_from_DX_port
    output logic              o_opcode_str_w, // Opcode str write
    output logic              o_opcode_x86_INT_n,                           // interrupt_type
    output logic              o_opcode_x86_INT_3,                           // interrupt_type
    output logic              o_opcode_x86_INT_4,                           // interrupt_type
    output logic              o_opcode_x86_IRET,                            // interrupt_return
    output logic              o_opcode_x86_Jcc_short,                       // jump_if_cond_is_met
    output logic              o_opcode_x86_JCXZ,                            // jump_on_CX_zero
    output logic              o_opcode_x86_JMP_to_same_segment_short, // Opcode x86 jump to same segment short
    output logic              o_opcode_x86_JMP_to_same_segment_direct, // Opcode x86 jump to same segment direct
    output logic              o_opcode_x86_JMP_to_same_segment_indirect, // Opcode x86 jump to same segment indirect
    output logic              o_opcode_x86_JMP_to_other_segment_direct, // Opcode x86 jump to other segment direct
    output logic              o_opcode_x86_JMP_to_other_segment_indirect, // Opcode x86 jump to other segment indirect
    output logic              o_opcode_x86_LAHF,                            // load_flags_to_ah
    output logic              o_opcode_x86_LDS,                             // load_pointer_to_DS
    output logic              o_opcode_x86_LEA,                             // load_effective_address_to_reg
    output logic              o_opcode_x86_LEAVE,                           // high_level_procedure_exit
    output logic              o_opcode_x86_LES,                             // load_pointer_to_ES
    output logic              o_opcode_x86_LODS,                            // load_string_operand
    output logic              o_opcode_x86_LOOP,                            // count
    output logic              o_opcode_x86_LOOPZ,                           // count_while_zero
    output logic              o_opcode_x86_LOOPNZ,                          // count_while_not_zero
    output logic              o_opcode_x86_MOV_reg_to_reg_mem, // Opcode x86 mov register to register memory
    output logic              o_opcode_x86_MOV_reg_mem_to_reg, // Opcode x86 mov register memory to register
    output logic              o_opcode_x86_MOV_imm_to_reg_mem, // Opcode x86 mov immediate to register memory
    output logic              o_opcode_x86_MOV_imm_to_reg, // Opcode x86 mov immediate to register
    output logic              o_opcode_x86_MOV_mem_to_acc, // Opcode x86 mov memory to accumulator
    output logic              o_opcode_x86_MOV_acc_to_mem, // Opcode x86 mov accumulator to memory
    output logic              o_opcode_x86_MOV_reg_mem_to_sreg, // Opcode x86 mov register memory to segment register
    output logic              o_opcode_x86_MOV_sreg_to_reg_mem, // Opcode x86 mov segment register to register memory
    output logic              o_opcode_x86_MOVS,                            // move_data_from_string_to_string
    output logic              o_opcode_x86_MUL_acc_with_reg_mem, // Opcode x86 multiplication accumulator with register memory
    output logic              o_opcode_x86_NEG,                             // two_s_complement_negation
    output logic              o_opcode_x86_NOP,                             // no_operation
    output logic              o_opcode_x86_NOT,                             // one_s_complement_negation
    output logic              o_opcode_x86_OR_reg_to_reg_mem, // Opcode x86 or register to register memory
    output logic              o_opcode_x86_OR_reg_mem_to_reg, // Opcode x86 or register memory to register
    output logic              o_opcode_x86_OR_imm_to_reg_mem, // Opcode x86 or immediate to register memory
    output logic              o_opcode_x86_OR_imm_to_acc, // Opcode x86 or immediate to accumulator
    output logic              o_opcode_x86_OUT_port_fixed, // Opcode x86 out port fixed
    output logic              o_opcode_x86_OUT_port_variable, // Opcode x86 out port variable
    output logic              o_opcode_x86_OUTS,                            // output_string
    output logic              o_opcode_x86_POP_reg_mem, // Opcode x86 pop register memory
    output logic              o_opcode_x86_POP_reg, // Opcode x86 pop register
    output logic              o_opcode_x86_POP_sreg_2, // Opcode x86 pop segment register 2
    output logic              o_opcode_x86_POPA,                            // popa_gpr
    output logic              o_opcode_x86_POPF,                            // popf_flags
    output logic              o_opcode_x86_PUSH_reg_mem, // Opcode x86 push register memory
    output logic              o_opcode_x86_PUSH_reg, // Opcode x86 push register
    output logic              o_opcode_x86_PUSH_sreg_2, // Opcode x86 push segment register 2
    output logic              o_opcode_x86_PUSH_imm, // Opcode x86 push immediate
    output logic              o_opcode_x86_PUSHA,                           // pusha_gpr
    output logic              o_opcode_x86_PUSHF,                           // pushf_flags
    output logic              o_opcode_x86_RCL_reg_mem_by_1, // Opcode x86 rcl register memory by 1
    output logic              o_opcode_x86_RCL_reg_mem_by_CL, // Opcode x86 rcl register memory by count low
    output logic              o_opcode_x86_RCL_reg_mem_by_imm, // Opcode x86 rcl register memory by immediate
    output logic              o_opcode_x86_RCR_reg_mem_by_1, // Opcode x86 rcr register memory by 1
    output logic              o_opcode_x86_RCR_reg_mem_by_CL, // Opcode x86 rcr register memory by count low
    output logic              o_opcode_x86_RCR_reg_mem_by_imm, // Opcode x86 rcr register memory by immediate
    output logic              o_opcode_x86_RET_near,                        // ret
    output logic              o_opcode_x86_RET_near_imm,                    // ret
    output logic              o_opcode_x86_RET_far,                         // ret
    output logic              o_opcode_x86_RET_far_imm,                     // ret
    output logic              o_opcode_x86_ROL_reg_mem_by_1, // Opcode x86 rol register memory by 1
    output logic              o_opcode_x86_ROL_reg_mem_by_CL, // Opcode x86 rol register memory by count low
    output logic              o_opcode_x86_ROL_reg_mem_by_imm, // Opcode x86 rol register memory by immediate
    output logic              o_opcode_x86_ROR_reg_mem_by_1, // Opcode x86 ror register memory by 1
    output logic              o_opcode_x86_ROR_reg_mem_by_CL, // Opcode x86 ror register memory by count low
    output logic              o_opcode_x86_ROR_reg_mem_by_imm, // Opcode x86 ror register memory by immediate
    output logic              o_opcode_x86_SAHF,                            // store_ah_to_flags
    output logic              o_opcode_x86_SAR_reg_mem_by_1, // Opcode x86 sar register memory by 1
    output logic              o_opcode_x86_SAR_reg_mem_by_CL, // Opcode x86 sar register memory by count low
    output logic              o_opcode_x86_SAR_reg_mem_by_imm, // Opcode x86 sar register memory by immediate
    output logic              o_opcode_x86_SBB_reg_to_reg_mem, // Opcode x86 sbb register to register memory
    output logic              o_opcode_x86_SBB_reg_mem_to_reg, // Opcode x86 sbb register memory to register
    output logic              o_opcode_x86_SBB_imm_to_reg_mem, // Opcode x86 sbb immediate to register memory
    output logic              o_opcode_x86_SBB_imm_to_acc, // Opcode x86 sbb immediate to accumulator
    output logic              o_opcode_x86_SCAS,                            // scan_string
    output logic              o_opcode_x86_SHL_reg_mem_by_1, // Opcode x86 shl register memory by 1
    output logic              o_opcode_x86_SHL_reg_mem_by_CL, // Opcode x86 shl register memory by count low
    output logic              o_opcode_x86_SHL_reg_mem_by_imm, // Opcode x86 shl register memory by immediate
    output logic              o_opcode_x86_SHR_reg_mem_by_1, // Opcode x86 shr register memory by 1
    output logic              o_opcode_x86_SHR_reg_mem_by_CL, // Opcode x86 shr register memory by count low
    output logic              o_opcode_x86_SHR_reg_mem_by_imm, // Opcode x86 shr register memory by immediate
    output logic              o_opcode_x86_STC,                             // carry
    output logic              o_opcode_x86_STD,                             // dir
    output logic              o_opcode_x86_STI,                             // int_en
    output logic              o_opcode_x86_STOS,                            // store_string_data
    output logic              o_opcode_x86_SUB_reg_to_reg_mem, // Opcode x86 subtraction register to register memory
    output logic              o_opcode_x86_SUB_reg_mem_to_reg, // Opcode x86 subtraction register memory to register
    output logic              o_opcode_x86_SUB_imm_to_reg_mem, // Opcode x86 subtraction immediate to register memory
    output logic              o_opcode_x86_SUB_imm_to_acc, // Opcode x86 subtraction immediate to accumulator
    output logic              o_opcode_x86_TEST_reg_mem_and_reg, // Opcode x86 test register memory and register
    output logic              o_opcode_x86_TEST_imm_and_reg_mem, // Opcode x86 test immediate and register memory
    output logic              o_opcode_x86_TEST_imm_to_acc, // Opcode x86 test immediate to accumulator
    output logic              o_opcode_x86_WAIT,                            // wait
    output logic              o_opcode_x86_XCHG_reg_mem_with_reg, // Opcode x86 xchg register memory with register
    output logic              o_opcode_x86_XCHG_reg_with_acc_short, // Opcode x86 xchg register with accumulator short
    output logic              o_opcode_x86_XLAT,                            // table_look_up_translation
    output logic              o_opcode_x86_XOR_reg_to_reg_mem, // Opcode x86 xor register to register memory
    output logic              o_opcode_x86_XOR_reg_mem_to_reg, // Opcode x86 xor register memory to register
    output logic              o_opcode_x86_XOR_imm_to_reg_mem, // Opcode x86 xor immediate to register memory
    output logic              o_opcode_x86_XOR_imm_to_acc, // Opcode x86 xor immediate to accumulator
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // 8086 base + 80186 instructions

    // Shared opcode-group and ModR/M reg-field predicates.
    // Instruction field comparisons.
    wire logic instr_b0_eq_06          = (i_instruction[0][ 7: 0] == 8'h06);
    wire logic instr_b0_eq_07          = (i_instruction[0][ 7: 0] == 8'h07);
    wire logic instr_b0_eq_0e          = (i_instruction[0][ 7: 0] == 8'h0E);
    wire logic instr_b0_eq_16          = (i_instruction[0][ 7: 0] == 8'h16);
    wire logic instr_b0_eq_17          = (i_instruction[0][ 7: 0] == 8'h17);
    wire logic instr_b0_eq_1e          = (i_instruction[0][ 7: 0] == 8'h1E);
    wire logic instr_b0_eq_1f          = (i_instruction[0][ 7: 0] == 8'h1F);
    wire logic instr_b0_eq_8f          = (i_instruction[0][ 7: 0] == 8'b1000_1111);
    wire logic instr_b0_eq_d4          = (i_instruction[0][ 7: 0] == 8'b1101_0100);
    wire logic instr_b0_eq_d5          = (i_instruction[0][ 7: 0] == 8'b1101_0101);
    wire logic instr_b0_bit_0_eq_0     = (i_instruction[0][0]     == 1'b0);
    wire logic instr_b0_bit_0_eq_1     = (i_instruction[0][0]     == 1'b1);
    wire logic instr_b0_bits_2_0_ne_0  = (i_instruction[0][ 2: 0] != 3'b000);
    wire logic instr_b0_bits_7_1_eq_63 = (i_instruction[0][ 7: 1] == 7'b1100_011);
    wire logic instr_b0_bits_7_1_eq_7f = (i_instruction[0][ 7: 1] == 7'b1111_111);
    wire logic instr_b0_bits_7_2_eq_1a = (i_instruction[0][ 7: 2] == 6'b0110_10);
    wire logic instr_b0_bits_7_3_eq_12 = (i_instruction[0][ 7: 3] == 5'b1001_0);
    wire logic instr_b1_eq_0a          = (i_instruction[1][ 7: 0] == 8'b0000_1010);

    wire logic is_alu_imm_group     = (i_instruction[0][ 7: 2] == 6'b1000_00);
    wire logic is_f6_f7_group       = (i_instruction[0][ 7: 1] == 7'b1111_011);
    wire logic is_shift_by1_group   = (i_instruction[0][ 7: 1] == 7'b1101_000);
    wire logic is_shift_bycl_group  = (i_instruction[0][ 7: 1] == 7'b1101_001);
    wire logic is_shift_byimm_group = (i_instruction[0][ 7: 1] == 7'b1100_000);
    wire logic is_ff_group          = (i_instruction[0][ 7: 0] == 8'b1111_1111);
    wire logic modrm_reg_is_000     = (i_instruction[1][ 5: 3] == 3'b000);
    wire logic modrm_reg_is_001     = (i_instruction[1][ 5: 3] == 3'b001);
    wire logic modrm_reg_is_010     = (i_instruction[1][ 5: 3] == 3'b010);
    wire logic modrm_reg_is_011     = (i_instruction[1][ 5: 3] == 3'b011);
    wire logic modrm_reg_is_100     = (i_instruction[1][ 5: 3] == 3'b100);
    wire logic modrm_reg_is_101     = (i_instruction[1][ 5: 3] == 3'b101);
    wire logic modrm_reg_is_110     = (i_instruction[1][ 5: 3] == 3'b110);
    wire logic modrm_reg_is_111     = (i_instruction[1][ 5: 3] == 3'b111);

    // ============================================================
    // Integer arithmetic and adjustment
    // ============================================================
    assign o_opcode_x86_AAA                          = (i_instruction[0][ 7: 0] == 8'b0011_0111); // ASCII_adjust_after_add
    assign o_opcode_x86_AAD                          = instr_b0_eq_d5 & instr_b1_eq_0a; // ASCII_AX_before_div
    assign o_opcode_x86_AAM                          = instr_b0_eq_d4 & instr_b1_eq_0a; // ASCII_AX_after_mul
    assign o_opcode_x86_AAS                          = (i_instruction[0][ 7: 0] == 8'b0011_1111); // ASCII_adjust_after_sub
    assign o_opcode_x86_ADC_reg_to_reg_mem           = (i_instruction[0][ 7: 1] == 7'b0001_000);
    assign o_opcode_x86_ADC_reg_mem_to_reg           = (i_instruction[0][ 7: 1] == 7'b0001_001);
    assign o_opcode_x86_ADC_imm_to_reg_mem           = is_alu_imm_group & modrm_reg_is_010;
    assign o_opcode_x86_ADC_imm_to_acc               = (i_instruction[0][ 7: 1] == 7'b0001_010);
    assign o_opcode_x86_ADD_reg_to_reg_mem           = (i_instruction[0][ 7: 1] == 7'b0000_000);
    assign o_opcode_x86_ADD_reg_mem_to_reg           = (i_instruction[0][ 7: 1] == 7'b0000_001);
    assign o_opcode_x86_ADD_imm_to_reg_mem           = is_alu_imm_group & modrm_reg_is_000;
    assign o_opcode_x86_ADD_imm_to_acc               = (i_instruction[0][ 7: 1] == 7'b0000_010);
    assign o_opcode_x86_CBW                          = (i_instruction[0][ 7: 0] == 8'b1001_1000); // convert_byte_to_word
    assign o_opcode_x86_CMP_mem_with_reg             = (i_instruction[0][ 7: 1] == 7'b0011_100);
    assign o_opcode_x86_CMP_reg_with_mem             = (i_instruction[0][ 7: 1] == 7'b0011_101);
    assign o_opcode_x86_CMP_imm_with_reg_mem         = is_alu_imm_group & modrm_reg_is_111;
    assign o_opcode_x86_CMP_imm_to_acc               = (i_instruction[0][ 7: 1] == 7'b0011_110);
    assign o_opcode_x86_CWD                          = (i_instruction[0][ 7: 0] == 8'b1001_1001); // convert_word_to_double
    assign o_opcode_x86_DAA                          = (i_instruction[0][ 7: 0] == 8'b0010_0111); // decimal_adjust_AL_after_add
    assign o_opcode_x86_DAS                          = (i_instruction[0][ 7: 0] == 8'b0010_1111); // decimal_adjust_AL_after_sub
    assign o_opcode_x86_DEC_reg_mem                  = instr_b0_bits_7_1_eq_7f & modrm_reg_is_001;
    assign o_opcode_x86_DEC_reg                      = (i_instruction[0][ 7: 3] == 5'b0100_1);
    assign o_opcode_x86_DIV_acc_by_reg_mem           = is_f6_f7_group & modrm_reg_is_110;
    assign o_opcode_x86_IDIV_acc_by_reg_mem          = is_f6_f7_group & modrm_reg_is_111;
    assign o_opcode_x86_IMUL_acc_with_reg_mem        = is_f6_f7_group          & modrm_reg_is_101;
    assign o_opcode_x86_IMUL_reg_mem_with_imm_to_reg = instr_b0_bits_7_2_eq_1a & instr_b0_bit_0_eq_1;
    assign o_opcode_x86_INC_reg_mem                  = instr_b0_bits_7_1_eq_7f & modrm_reg_is_000;
    assign o_opcode_x86_INC_reg                      = (i_instruction[0][ 7: 3] == 5'b0100_0);
    assign o_opcode_x86_MUL_acc_with_reg_mem         = is_f6_f7_group & modrm_reg_is_100;
    assign o_opcode_x86_NEG                          = is_f6_f7_group & modrm_reg_is_011; // two_s_complement_negation
    assign o_opcode_x86_SBB_reg_to_reg_mem           = (i_instruction[0][ 7: 1] == 7'b0001_100);
    assign o_opcode_x86_SBB_reg_mem_to_reg           = (i_instruction[0][ 7: 1] == 7'b0001_101);
    assign o_opcode_x86_SBB_imm_to_reg_mem           = is_alu_imm_group & modrm_reg_is_011;
    assign o_opcode_x86_SBB_imm_to_acc               = (i_instruction[0][ 7: 1] == 7'b0001_110);
    assign o_opcode_x86_SUB_reg_to_reg_mem           = (i_instruction[0][ 7: 1] == 7'b0010_100);
    assign o_opcode_x86_SUB_reg_mem_to_reg           = (i_instruction[0][ 7: 1] == 7'b0010_101);
    assign o_opcode_x86_SUB_imm_to_reg_mem           = is_alu_imm_group & modrm_reg_is_101;
    assign o_opcode_x86_SUB_imm_to_acc               = (i_instruction[0][ 7: 1] == 7'b0010_110);

    // ============================================================
    // Bitwise and bit manipulation
    // ============================================================
    assign o_opcode_x86_AND_reg_to_reg_mem   = (i_instruction[0][ 7: 1] == 7'b0010_000);
    assign o_opcode_x86_AND_reg_mem_to_reg   = (i_instruction[0][ 7: 1] == 7'b0010_001);
    assign o_opcode_x86_AND_imm_to_reg_mem   = is_alu_imm_group & modrm_reg_is_100;
    assign o_opcode_x86_AND_imm_to_acc       = (i_instruction[0][ 7: 1] == 7'b0010_010);
    assign o_opcode_x86_NOT                  = is_f6_f7_group & modrm_reg_is_010; // one_s_complement_negation
    assign o_opcode_x86_OR_reg_to_reg_mem    = (i_instruction[0][ 7: 1] == 7'b0000_100);
    assign o_opcode_x86_OR_reg_mem_to_reg    = (i_instruction[0][ 7: 1] == 7'b0000_101);
    assign o_opcode_x86_OR_imm_to_reg_mem    = is_alu_imm_group & modrm_reg_is_001;
    assign o_opcode_x86_OR_imm_to_acc        = (i_instruction[0][ 7: 1] == 7'b0000_110);
    assign o_opcode_x86_TEST_reg_mem_and_reg = (i_instruction[0][ 7: 1] == 7'b1000_010);
    assign o_opcode_x86_TEST_imm_and_reg_mem = is_f6_f7_group & modrm_reg_is_000;
    assign o_opcode_x86_TEST_imm_to_acc      = (i_instruction[0][ 7: 1] == 7'b1010_100);
    assign o_opcode_x86_XOR_reg_to_reg_mem   = (i_instruction[0][ 7: 1] == 7'b0011_000);
    assign o_opcode_x86_XOR_reg_mem_to_reg   = (i_instruction[0][ 7: 1] == 7'b0011_001);
    assign o_opcode_x86_XOR_imm_to_reg_mem   = is_alu_imm_group & modrm_reg_is_110;
    assign o_opcode_x86_XOR_imm_to_acc       = (i_instruction[0][ 7: 1] == 7'b0011_010);

    // ============================================================
    // Shift and rotate
    // ============================================================
    assign o_opcode_x86_RCL_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_010;
    assign o_opcode_x86_RCL_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_010;
    assign o_opcode_x86_RCL_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_010;
    assign o_opcode_x86_RCR_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_011;
    assign o_opcode_x86_RCR_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_011;
    assign o_opcode_x86_RCR_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_011;
    assign o_opcode_x86_ROL_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_000;
    assign o_opcode_x86_ROL_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_000;
    assign o_opcode_x86_ROL_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_000;
    assign o_opcode_x86_ROR_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_001;
    assign o_opcode_x86_ROR_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_001;
    assign o_opcode_x86_ROR_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_001;
    assign o_opcode_x86_SAR_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_111;
    assign o_opcode_x86_SAR_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_111;
    assign o_opcode_x86_SAR_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_111;
    assign o_opcode_x86_SHL_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_100;
    assign o_opcode_x86_SHL_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_100;
    assign o_opcode_x86_SHL_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_100;
    assign o_opcode_x86_SHR_reg_mem_by_1   = is_shift_by1_group   & modrm_reg_is_101;
    assign o_opcode_x86_SHR_reg_mem_by_CL  = is_shift_bycl_group  & modrm_reg_is_101;
    assign o_opcode_x86_SHR_reg_mem_by_imm = is_shift_byimm_group & modrm_reg_is_101;

    // ============================================================
    // Data transfer and conversion
    // ============================================================
    assign o_opcode_x86_LDS                     = (i_instruction[0][ 7: 0] == 8'b1100_0101); // load_pointer_to_DS
    assign o_opcode_x86_LEA                     = (i_instruction[0][ 7: 0] == 8'b1000_1101); // load_effective_address_to_reg
    assign o_opcode_x86_LES                     = (i_instruction[0][ 7: 0] == 8'b1100_0100); // load_pointer_to_ES
    assign o_opcode_x86_MOV_reg_to_reg_mem      = (i_instruction[0][ 7: 1] == 7'b1000_100);
    assign o_opcode_x86_MOV_reg_mem_to_reg      = (i_instruction[0][ 7: 1] == 7'b1000_101);
    assign o_opcode_x86_MOV_imm_to_reg_mem      = instr_b0_bits_7_1_eq_63 & modrm_reg_is_000;
    assign o_opcode_x86_MOV_imm_to_reg          = (i_instruction[0][ 7: 4] == 4'b1011);
    assign o_opcode_x86_MOV_mem_to_acc          = (i_instruction[0][ 7: 1] == 7'b1010_000);
    assign o_opcode_x86_MOV_acc_to_mem          = (i_instruction[0][ 7: 1] == 7'b1010_001);
    assign o_opcode_x86_MOV_reg_mem_to_sreg     = (i_instruction[0][ 7: 0] == 8'b1000_1110);
    assign o_opcode_x86_MOV_sreg_to_reg_mem     = (i_instruction[0][ 7: 0] == 8'b1000_1100);
    assign o_opcode_x86_XCHG_reg_mem_with_reg   = (i_instruction[0][ 7: 1] == 7'b1000_011);
    assign o_opcode_x86_XCHG_reg_with_acc_short = instr_b0_bits_7_3_eq_12 & instr_b0_bits_2_0_ne_0;
    assign o_opcode_x86_XLAT                    = (i_instruction[0][ 7: 0] == 8'b1101_0111); // table_look_up_translation

    // ============================================================
    // Stack operations
    // ============================================================
    assign o_opcode_x86_ENTER       = (i_instruction[0][ 7: 0] == 8'b1100_1000); // enter_procedure
    assign o_opcode_x86_LEAVE       = (i_instruction[0][ 7: 0] == 8'b1100_1001); // high_level_procedure_exit
    assign o_opcode_x86_POP_reg_mem = instr_b0_eq_8f & modrm_reg_is_000;
    assign o_opcode_x86_POP_reg     = (i_instruction[0][ 7: 3] == 5'b0101_1);
    // One-byte POP ES/SS/DS (07/17/1F). Do not sample instruction[1] — that is the
    // next opcode (e.g. FreeDOS boot self-mod ends with 1F before B9 MOV CX).
    assign o_opcode_x86_POP_sreg_2   =
        instr_b0_eq_07 |
        instr_b0_eq_17 |
        instr_b0_eq_1f;
    assign o_opcode_x86_POPA         = (i_instruction[0][ 7: 0] == 8'b0110_0001); // popa_gpr
    assign o_opcode_x86_POPF         = (i_instruction[0][ 7: 0] == 8'b1001_1101); // popf_flags
    assign o_opcode_x86_PUSH_reg_mem = is_ff_group & modrm_reg_is_110;
    assign o_opcode_x86_PUSH_reg     = (i_instruction[0][ 7: 3] == 5'b0101_0);
    // One-byte PUSH ES/CS/SS/DS (06/0E/16/1E)
    assign o_opcode_x86_PUSH_sreg_2 =
        instr_b0_eq_06 |
        instr_b0_eq_0e |
        instr_b0_eq_16 |
        instr_b0_eq_1e;
    assign o_opcode_x86_PUSH_imm    = instr_b0_bits_7_2_eq_1a & instr_b0_bit_0_eq_0;
    assign o_opcode_x86_PUSHA       = (i_instruction[0][ 7: 0] == 8'b0110_0000); // pusha_gpr
    assign o_opcode_x86_PUSHF       = (i_instruction[0][ 7: 0] == 8'b1001_1100); // pushf_flags

    // ============================================================
    // Control transfer and interrupts
    // ============================================================
    assign o_opcode_x86_CALL_in_same_segment_direct    = (i_instruction[0][ 7: 0] == 8'b1110_1000);
    assign o_opcode_x86_CALL_in_same_segment_indirect  = is_ff_group & modrm_reg_is_010;
    assign o_opcode_x86_CALL_in_other_segment_direct   = (i_instruction[0][ 7: 0] == 8'b1001_1010);
    assign o_opcode_x86_CALL_in_other_segment_indirect = is_ff_group & modrm_reg_is_011;
    assign o_opcode_x86_INT_n                          = (i_instruction[0][ 7: 0] == 8'b1100_1101); // interrupt_type
    assign o_opcode_x86_INT_3                          = (i_instruction[0][ 7: 0] == 8'b1100_1100); // interrupt_type
    assign o_opcode_x86_INT_4                          = (i_instruction[0][ 7: 0] == 8'b1100_1110); // interrupt_type
    assign o_opcode_x86_IRET                           = (i_instruction[0][ 7: 0] == 8'b1100_1111); // interrupt_return
    assign o_opcode_x86_Jcc_short                      = (i_instruction[0][ 7: 4] == 4'b0111); // jump_if_cond_is_met
    assign o_opcode_x86_JCXZ                           = (i_instruction[0][ 7: 0] == 8'b1110_0011); // jump_on_CX_zero
    assign o_opcode_x86_JMP_to_same_segment_short      = (i_instruction[0][ 7: 0] == 8'b1110_1011);
    assign o_opcode_x86_JMP_to_same_segment_direct     = (i_instruction[0][ 7: 0] == 8'b1110_1001);
    assign o_opcode_x86_JMP_to_same_segment_indirect   = is_ff_group & modrm_reg_is_100;
    assign o_opcode_x86_JMP_to_other_segment_direct    = (i_instruction[0][ 7: 0] == 8'b1110_1010);
    assign o_opcode_x86_JMP_to_other_segment_indirect  = is_ff_group & modrm_reg_is_101;
    assign o_opcode_x86_LOOP                           = (i_instruction[0][ 7: 0] == 8'b1110_0010); // count
    assign o_opcode_x86_LOOPZ                          = (i_instruction[0][ 7: 0] == 8'b1110_0001); // count_while_zero
    assign o_opcode_x86_LOOPNZ                         = (i_instruction[0][ 7: 0] == 8'b1110_0000); // count_while_not_zero
    assign o_opcode_x86_RET_near                       = (i_instruction[0][ 7: 0] == 8'b1100_0011); // ret
    assign o_opcode_x86_RET_near_imm                   = (i_instruction[0][ 7: 0] == 8'b1100_0010); // ret
    assign o_opcode_x86_RET_far                        = (i_instruction[0][ 7: 0] == 8'b1100_1011); // ret
    assign o_opcode_x86_RET_far_imm                    = (i_instruction[0][ 7: 0] == 8'b1100_1010); // ret

    // ============================================================
    // Flag operations
    // ============================================================
    assign o_opcode_x86_CLC  = (i_instruction[0][ 7: 0] == 8'b1111_1000); // carry
    assign o_opcode_x86_CLD  = (i_instruction[0][ 7: 0] == 8'b1111_1100); // dir
    assign o_opcode_x86_CLI  = (i_instruction[0][ 7: 0] == 8'b1111_1010); // int_en
    assign o_opcode_x86_CMC  = (i_instruction[0][ 7: 0] == 8'b1111_0101); // carry
    assign o_opcode_x86_LAHF = (i_instruction[0][ 7: 0] == 8'b1001_1111); // load_flags_to_ah
    assign o_opcode_x86_SAHF = (i_instruction[0][ 7: 0] == 8'b1001_1110); // store_ah_to_flags
    assign o_opcode_x86_STC  = (i_instruction[0][ 7: 0] == 8'b1111_1001); // carry
    assign o_opcode_x86_STD  = (i_instruction[0][ 7: 0] == 8'b1111_1101); // dir
    assign o_opcode_x86_STI  = (i_instruction[0][ 7: 0] == 8'b1111_1011); // int_en

    // ============================================================
    // String instructions
    // ============================================================
    assign o_opcode_x86_CMPS = (i_instruction[0][ 7: 1] == 7'b1010_011); // compare_string_operands
    assign o_opcode_x86_INS  = (i_instruction[0][ 7: 1] == 7'b0110_110); // input_from_DX_port
    // STRING W bit (string branch only)
    assign o_opcode_str_w    = i_instruction[0][0];
    assign o_opcode_x86_LODS = (i_instruction[0][ 7: 1] == 7'b1010_110); // load_string_operand
    assign o_opcode_x86_MOVS = (i_instruction[0][ 7: 1] == 7'b1010_010); // move_data_from_string_to_string
    assign o_opcode_x86_OUTS = (i_instruction[0][ 7: 1] == 7'b0110_111); // output_string
    assign o_opcode_x86_SCAS = (i_instruction[0][ 7: 1] == 7'b1010_111); // scan_string
    assign o_opcode_x86_STOS = (i_instruction[0][ 7: 1] == 7'b1010_101); // store_string_data

    // ============================================================
    // Port I/O
    // ============================================================
    assign o_opcode_x86_IN_port_fixed     = (i_instruction[0][ 7: 1] == 7'b1110_010);
    assign o_opcode_x86_IN_port_variable  = (i_instruction[0][ 7: 1] == 7'b1110_110);
    assign o_opcode_x86_OUT_port_fixed    = (i_instruction[0][ 7: 1] == 7'b1110_011);
    assign o_opcode_x86_OUT_port_variable = (i_instruction[0][ 7: 1] == 7'b1110_111);

    // ============================================================
    // Bounds and processor control
    // ============================================================
    assign o_opcode_x86_BOUND = (i_instruction[0][ 7: 0] == 8'b0110_0010); // check_array_against_bounds
    assign o_opcode_x86_HLT   = (i_instruction[0][ 7: 0] == 8'b1111_0100); // halt
    assign o_opcode_x86_NOP   = (i_instruction[0][ 7: 0] == 8'b1001_0000); // no_operation
    assign o_opcode_x86_WAIT  = (i_instruction[0][ 7: 0] == 8'b1001_1011); // wait

endmodule
