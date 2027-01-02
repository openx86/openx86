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
//  File       : dec_x86_operand_field.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Determines per-instruction operand field presence and formats from the
//  one-hot opcode decode signals.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction, i_opcode_x86_CMOVcc,
//  i_opcode_ext_2byte, i_opcode_ext_modrm, i_opcode_ext_imm8,
//  i_opcode_x86_AAA, i_opcode_x86_AAD, among others.
//
//  The output interface includes o_tttn, o_gpr_reg_index_valid,
//  o_gpr_reg_index, o_seg_reg_index_valid, o_seg_reg_index, o_w_valid, o_w,
//  among others.
//
//  Continuous assignments include o_decode_error = 1'b0; o_tttn =
//  tttn_at_1_3_0 ? i_instruction[1][ 3: 0] : tttn_at_0_3_0 ? i_instruction[0][
//  3: 0] : 4'b0000; o_seg_reg_index_valid = sreg3_at_1_5_3 | sreg2_at_0_4_3 |
//  1'b0; o_gpr_reg_index_valid = reg_1_at_0_2_0 | reg_1_at_1_5_3 |
//  reg_1_at_1_2_0 | reg_1_at_2_2_0 | 1'b0; o_w_valid = w_at_0_0 | w_at_0_3 |
//  w_at_1_0 | 1'b0.
//
//  Interface control equations include o_s_valid = s_at_0_1 | 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"

module dec_x86_operand_field (
    // 4-byte instruction slice already aligned past prefixes; combined with i_opcode_x86_* hits to select the field layout
    input  logic [3: 0][7: 0] i_instruction, // Instruction
    input  logic              i_opcode_x86_CMOVcc,                          // conditional_move
    input  logic              i_opcode_ext_2byte, // Opcode external 2byte
    input  logic              i_opcode_ext_modrm, // Opcode external modrm
    input  logic              i_opcode_ext_imm8, // Opcode external imm8
    input  logic              i_opcode_x86_AAA,                             // ASCII_adjust_after_add
    input  logic              i_opcode_x86_AAD,                             // ASCII_AX_before_div
    input  logic              i_opcode_x86_AAM,                             // ASCII_AX_after_mul
    input  logic              i_opcode_x86_AAS,                             // ASCII_adjust_after_sub
    input  logic              i_opcode_x86_ADC_reg_to_reg_mem, // Opcode x86 adc register to register memory
    input  logic              i_opcode_x86_ADC_reg_mem_to_reg, // Opcode x86 adc register memory to register
    input  logic              i_opcode_x86_ADC_imm_to_reg_mem, // Opcode x86 adc immediate to register memory
    input  logic              i_opcode_x86_ADC_imm_to_acc, // Opcode x86 adc immediate to accumulator
    input  logic              i_opcode_x86_ADD_reg_to_reg_mem, // Opcode x86 add register to register memory
    input  logic              i_opcode_x86_ADD_reg_mem_to_reg, // Opcode x86 add register memory to register
    input  logic              i_opcode_x86_ADD_imm_to_reg_mem, // Opcode x86 add immediate to register memory
    input  logic              i_opcode_x86_ADD_imm_to_acc, // Opcode x86 add immediate to accumulator
    input  logic              i_opcode_x86_AND_reg_to_reg_mem, // Opcode x86 and register to register memory
    input  logic              i_opcode_x86_AND_reg_mem_to_reg, // Opcode x86 and register memory to register
    input  logic              i_opcode_x86_AND_imm_to_reg_mem, // Opcode x86 and immediate to register memory
    input  logic              i_opcode_x86_AND_imm_to_acc, // Opcode x86 and immediate to accumulator
    input  logic              i_opcode_x86_ARPL,                            // adjust_RPL_field_of_selector
    input  logic              i_opcode_x86_BOUND,                           // check_array_against_bounds
    input  logic              i_opcode_x86_BSF,                             // bit_scan_forward
    input  logic              i_opcode_x86_BSR,                             // bit_scan_reverse
    input  logic              i_opcode_x86_BSWAP,                           // byte_swap
    input  logic              i_opcode_x86_BT_reg_mem_with_imm, // Opcode x86 bt register memory with immediate
    input  logic              i_opcode_x86_BT_reg_mem_with_reg, // Opcode x86 bt register memory with register
    input  logic              i_opcode_x86_BTC_reg_mem_with_imm, // Opcode x86 btc register memory with immediate
    input  logic              i_opcode_x86_BTC_reg_mem_with_reg, // Opcode x86 btc register memory with register
    input  logic              i_opcode_x86_BTR_reg_mem_with_imm, // Opcode x86 btr register memory with immediate
    input  logic              i_opcode_x86_BTR_reg_mem_with_reg, // Opcode x86 btr register memory with register
    input  logic              i_opcode_x86_BTS_reg_mem_with_imm, // Opcode x86 bts register memory with immediate
    input  logic              i_opcode_x86_BTS_reg_mem_with_reg, // Opcode x86 bts register memory with register
    input  logic              i_opcode_x86_CALL_in_same_segment_direct, // Opcode x86 call in same segment direct
    input  logic              i_opcode_x86_CALL_in_same_segment_indirect, // Opcode x86 call in same segment indirect
    input  logic              i_opcode_x86_CALL_in_other_segment_direct, // Opcode x86 call in other segment direct
    input  logic              i_opcode_x86_CALL_in_other_segment_indirect, // Opcode x86 call in other segment indirect
    input  logic              i_opcode_x86_CBW,                             // convert_byte_to_word
    input  logic              i_opcode_x86_CDQ,                             // convert_double_word_to_quad_word
    input  logic              i_opcode_x86_CLC,                             // carry
    input  logic              i_opcode_x86_CLD,                             // dir
    input  logic              i_opcode_x86_CLI,                             // int_en
    input  logic              i_opcode_x86_CLTS,                            // clear_task_switched_flag
    input  logic              i_opcode_x86_CMC,                             // carry
    input  logic              i_opcode_x86_CMP_mem_with_reg, // Opcode x86 cmp memory with register
    input  logic              i_opcode_x86_CMP_reg_with_mem, // Opcode x86 cmp register with memory
    input  logic              i_opcode_x86_CMP_imm_with_reg_mem, // Opcode x86 cmp immediate with register memory
    input  logic              i_opcode_x86_CMP,                             // imm_with_acc
    input  logic              i_opcode_x86_CMPS,                            // compare_string_operands
    input  logic              i_opcode_x86_CMPXCHG,                         // compare_and_exchange
    input  logic              i_opcode_x86_CPUID,                           // CPU_identification
    input  logic              i_opcode_x86_CWD,                             // convert_word_to_double
    input  logic              i_opcode_x86_CWDE,                            // convert_word_to_double
    input  logic              i_opcode_x86_DAA,                             // decimal_adjust_AL_after_add
    input  logic              i_opcode_x86_DAS,                             // decimal_adjust_AL_after_sub
    input  logic              i_opcode_x86_DEC_reg_mem, // Opcode x86 decode register memory
    input  logic              i_opcode_x86_DEC_reg, // Opcode x86 decode register
    input  logic              i_opcode_x86_DIV_acc_by_reg_mem, // Opcode x86 division accumulator by register memory
    input  logic              i_opcode_x86_HLT,                             // halt
    input  logic              i_opcode_x86_IDIV_acc_by_reg_mem, // Opcode x86 idiv accumulator by register memory
    input  logic              i_opcode_x86_IMUL_acc_with_reg_mem, // Opcode x86 imul accumulator with register memory
    input  logic              i_opcode_x86_IMUL_reg_with_reg_mem, // Opcode x86 imul register with register memory
    input  logic              i_opcode_x86_IMUL_reg_mem_with_imm_to_reg, // Opcode x86 imul register memory with immediate to register
    input  logic              i_opcode_x86_IN_port_fixed, // Opcode x86 in port fixed
    input  logic              i_opcode_x86_IN_port_variable, // Opcode x86 in port variable
    input  logic              i_opcode_x86_INC_reg_mem, // Opcode x86 inc register memory
    input  logic              i_opcode_x86_INC_reg, // Opcode x86 inc register
    input  logic              i_opcode_x86_INS,                             // input_from_DX_port
    input  logic              i_opcode_x86_INT_n,                           // interrupt_type
    input  logic              i_opcode_x86_INT_3,                           // interrupt_type
    input  logic              i_opcode_x86_INT_4,                           // interrupt_type
    input  logic              i_opcode_x86_INVD,                            // invalidate_cache
    input  logic              i_opcode_x86_INVLPG,                          // invalidate_TLB_entry
    input  logic              i_opcode_x86_INVPCID,                         // invalidate_process_ctx_id_without_pfx_operand_size
    input  logic              i_opcode_x86_IRET,                            // interrupt_return
    input  logic              i_opcode_x86_Jcc_short,                       // jump_if_cond_is_met
    input  logic              i_opcode_x86_Jcc_near,                        // jump_if_cond_is_met
    input  logic              i_opcode_x86_JCXZ,                            // jump_on_CX_zero
    input  logic              i_opcode_x86_JMP_to_same_segment_short, // Opcode x86 jump to same segment short
    input  logic              i_opcode_x86_JMP_to_same_segment_direct, // Opcode x86 jump to same segment direct
    input  logic              i_opcode_x86_JMP_to_same_segment_indirect, // Opcode x86 jump to same segment indirect
    input  logic              i_opcode_x86_JMP_to_other_segment_direct, // Opcode x86 jump to other segment direct
    input  logic              i_opcode_x86_JMP_to_other_segment_indirect, // Opcode x86 jump to other segment indirect
    input  logic              i_opcode_x86_LAHF,                            // load_flags_to_ah
    input  logic              i_opcode_x86_LAR,                             // load_access_rights_byte
    input  logic              i_opcode_x86_LDS,                             // load_pointer_to_DS
    input  logic              i_opcode_x86_LEA,                             // load_effective_address_to_reg
    input  logic              i_opcode_x86_ENTER,                           // enter_procedure
    input  logic              i_opcode_x86_LEAVE,                           // high_level_procedure_exit
    input  logic              i_opcode_x86_LES,                             // load_pointer_to_ES
    input  logic              i_opcode_x86_LFS,                             // load_pointer_to_FS
    input  logic              i_opcode_x86_LGDT,                            // load_global_descriptor_table_reg
    input  logic              i_opcode_x86_LGS,                             // load_pointer_to_GS
    input  logic              i_opcode_x86_LIDT,                            // load_interrupt_descriptor_table_reg
    input  logic              i_opcode_x86_LLDT,                            // load_local_descriptor_table_reg
    input  logic              i_opcode_x86_LMSW,                            // load_status_word
    input  logic              i_opcode_x86_LODS,                            // load_string_operand
    input  logic              i_opcode_x86_LOOP,                            // count
    input  logic              i_opcode_x86_LOOPZ,                           // count_while_zero
    input  logic              i_opcode_x86_LOOPNZ,                          // count_while_not_zero
    input  logic              i_opcode_x86_LSL,                             // load_segment_limit
    input  logic              i_opcode_x86_LSS,                             // load_pointer_to_SS
    input  logic              i_opcode_x86_LTR,                             // load_task_register
    input  logic              i_opcode_x86_MOV_reg_to_reg_mem, // Opcode x86 mov register to register memory
    input  logic              i_opcode_x86_MOV_reg_mem_to_reg, // Opcode x86 mov register memory to register
    input  logic              i_opcode_x86_MOV_imm_to_reg_mem, // Opcode x86 mov immediate to register memory
    input  logic              i_opcode_x86_MOV_imm_to_reg, // Opcode x86 mov immediate to register
    input  logic              i_opcode_x86_MOV_mem_to_acc, // Opcode x86 mov memory to accumulator
    input  logic              i_opcode_x86_MOV_acc_to_mem, // Opcode x86 mov accumulator to memory
    input  logic              i_opcode_x86_MOV_CR_from_reg, // Opcode x86 mov control register from register
    input  logic              i_opcode_x86_MOV_reg_from_CR, // Opcode x86 mov register from control register
    input  logic              i_opcode_x86_MOV_DR_from_reg, // Opcode x86 mov debug register from register
    input  logic              i_opcode_x86_MOV_reg_from_DR, // Opcode x86 mov register from debug register
    input  logic              i_opcode_x86_MOV_TR_from_reg, // Opcode x86 mov tr from register
    input  logic              i_opcode_x86_MOV_reg_from_TR, // Opcode x86 mov register from tr
    input  logic              i_opcode_x86_MOV_reg_mem_to_sreg, // Opcode x86 mov register memory to segment register
    input  logic              i_opcode_x86_MOV_sreg_to_reg_mem, // Opcode x86 mov segment register to register memory
    input  logic              i_opcode_x86_MOVBE_reg_mem_to_reg,            // move_data_after_swapping_bytes
    input  logic              i_opcode_x86_MOVBE_reg_to_reg_mem,            // move_data_after_swapping_bytes
    input  logic              i_opcode_x86_MOVS,                            // move_data_from_string_to_string
    input  logic              i_opcode_x86_MOVSX_reg_mem_to_reg,            // move_with_sign_extend
    input  logic              i_opcode_x86_MOVZX_reg_mem_to_reg,            // move_with_zero_extend
    input  logic              i_opcode_x86_MUL_acc_with_reg_mem, // Opcode x86 multiplication accumulator with register memory
    input  logic              i_opcode_x86_NEG,                             // two_s_complement_negation
    input  logic              i_opcode_x86_NOP,                             // no_operation
    input  logic              i_opcode_x86_NOP_multibyte,                   // no_operation
    input  logic              i_opcode_x86_NOT,                             // one_s_complement_negation
    input  logic              i_opcode_x86_OR_reg_to_reg_mem, // Opcode x86 or register to register memory
    input  logic              i_opcode_x86_OR_reg_mem_to_reg, // Opcode x86 or register memory to register
    input  logic              i_opcode_x86_OR_imm_to_reg_mem, // Opcode x86 or immediate to register memory
    input  logic              i_opcode_x86_OR_imm_to_acc, // Opcode x86 or immediate to accumulator
    input  logic              i_opcode_x86_OUT_port_fixed, // Opcode x86 out port fixed
    input  logic              i_opcode_x86_OUT_port_variable, // Opcode x86 out port variable
    input  logic              i_opcode_x86_OUTS,                            // output_string
    input  logic              i_opcode_x86_POP_reg_mem, // Opcode x86 pop register memory
    input  logic              i_opcode_x86_POP_reg, // Opcode x86 pop register
    input  logic              i_opcode_x86_POP_sreg_2, // Opcode x86 pop segment register 2
    input  logic              i_opcode_x86_POP_sreg_3, // Opcode x86 pop segment register 3
    input  logic              i_opcode_x86_POPA,                            // popa_gpr
    input  logic              i_opcode_x86_POPF,                            // popf_flags
    input  logic              i_opcode_x86_PUSH_reg_mem, // Opcode x86 push register memory
    input  logic              i_opcode_x86_PUSH_reg, // Opcode x86 push register
    input  logic              i_opcode_x86_PUSH_sreg_2, // Opcode x86 push segment register 2
    input  logic              i_opcode_x86_PUSH_sreg_3, // Opcode x86 push segment register 3
    input  logic              i_opcode_x86_PUSH_imm, // Opcode x86 push immediate
    input  logic              i_opcode_x86_PUSHA,                           // pusha_gpr
    input  logic              i_opcode_x86_PUSHF,                           // pushf_flags
    input  logic              i_opcode_x86_RCL_reg_mem_by_1, // Opcode x86 rcl register memory by 1
    input  logic              i_opcode_x86_RCL_reg_mem_by_CL, // Opcode x86 rcl register memory by count low
    input  logic              i_opcode_x86_RCL_reg_mem_by_imm, // Opcode x86 rcl register memory by immediate
    input  logic              i_opcode_x86_RCR_reg_mem_by_1, // Opcode x86 rcr register memory by 1
    input  logic              i_opcode_x86_RCR_reg_mem_by_CL, // Opcode x86 rcr register memory by count low
    input  logic              i_opcode_x86_RCR_reg_mem_by_imm, // Opcode x86 rcr register memory by immediate
    input  logic              i_opcode_x86_RDMSR,                           // read_from_model_specific_reg
    input  logic              i_opcode_x86_RDPMC,                           // read_performance_monitoring_counters
    input  logic              i_opcode_x86_RDTSC,                           // read_time_stamp_counter
    input  logic              i_opcode_x86_RDTSCP,                          // read_time_stamp_counter_and_processor_id
    input  logic              i_opcode_x86_RET_near,                        // ret
    input  logic              i_opcode_x86_RET_near_imm,                    // ret
    input  logic              i_opcode_x86_RET_far,                         // ret
    input  logic              i_opcode_x86_RET_far_imm,                     // ret
    input  logic              i_opcode_x86_ROL_reg_mem_by_1, // Opcode x86 rol register memory by 1
    input  logic              i_opcode_x86_ROL_reg_mem_by_CL, // Opcode x86 rol register memory by count low
    input  logic              i_opcode_x86_ROL_reg_mem_by_imm, // Opcode x86 rol register memory by immediate
    input  logic              i_opcode_x86_ROR_reg_mem_by_1, // Opcode x86 ror register memory by 1
    input  logic              i_opcode_x86_ROR_reg_mem_by_CL, // Opcode x86 ror register memory by count low
    input  logic              i_opcode_x86_ROR_reg_mem_by_imm, // Opcode x86 ror register memory by immediate
    input  logic              i_opcode_x86_RSM,                             // resume_from_system_management_mode
    input  logic              i_opcode_x86_SAHF,                            // store_ah_to_flags
    input  logic              i_opcode_x86_SAR_reg_mem_by_1, // Opcode x86 sar register memory by 1
    input  logic              i_opcode_x86_SAR_reg_mem_by_CL, // Opcode x86 sar register memory by count low
    input  logic              i_opcode_x86_SAR_reg_mem_by_imm, // Opcode x86 sar register memory by immediate
    input  logic              i_opcode_x86_SBB_reg_to_reg_mem, // Opcode x86 sbb register to register memory
    input  logic              i_opcode_x86_SBB_reg_mem_to_reg, // Opcode x86 sbb register memory to register
    input  logic              i_opcode_x86_SBB_imm_to_reg_mem, // Opcode x86 sbb immediate to register memory
    input  logic              i_opcode_x86_SBB_imm_to_acc, // Opcode x86 sbb immediate to accumulator
    input  logic              i_opcode_x86_SCAS,                            // scan_string
    input  logic              i_opcode_x86_SETcc,                           // byte_set_on_condition
    input  logic              i_opcode_x86_SHL_reg_mem_by_1, // Opcode x86 shl register memory by 1
    input  logic              i_opcode_x86_SHL_reg_mem_by_CL, // Opcode x86 shl register memory by count low
    input  logic              i_opcode_x86_SHL_reg_mem_by_imm, // Opcode x86 shl register memory by immediate
    input  logic              i_opcode_x86_SHLD_reg_mem_by_imm, // Opcode x86 shld register memory by immediate
    input  logic              i_opcode_x86_SHLD_reg_mem_by_CL, // Opcode x86 shld register memory by count low
    input  logic              i_opcode_x86_SHR_reg_mem_by_1, // Opcode x86 shr register memory by 1
    input  logic              i_opcode_x86_SHR_reg_mem_by_CL, // Opcode x86 shr register memory by count low
    input  logic              i_opcode_x86_SHR_reg_mem_by_imm, // Opcode x86 shr register memory by immediate
    input  logic              i_opcode_x86_SHRD_reg_mem_by_imm, // Opcode x86 shrd register memory by immediate
    input  logic              i_opcode_x86_SHRD_reg_mem_by_CL, // Opcode x86 shrd register memory by count low
    input  logic              i_opcode_x86_SIDT,                            // store_interrupt_descriptor_table_register
    input  logic              i_opcode_x86_SLDT,                            // store_local_descriptor_table_register
    input  logic              i_opcode_x86_SMSW,                            // store_machine_status_word
    input  logic              i_opcode_x86_STC,                             // set_carry_flag
    input  logic              i_opcode_x86_STD,                             // set_direction_flag
    input  logic              i_opcode_x86_STI,                             // set_interrupt_enable_flag
    input  logic              i_opcode_x86_STOS,                            // store_string_data
    input  logic              i_opcode_x86_STR,                             // store_task_register
    input  logic              i_opcode_x86_SUB_reg_to_reg_mem, // Opcode x86 subtraction register to register memory
    input  logic              i_opcode_x86_SUB_reg_mem_to_reg, // Opcode x86 subtraction register memory to register
    input  logic              i_opcode_x86_SUB_imm_to_reg_mem, // Opcode x86 subtraction immediate to register memory
    input  logic              i_opcode_x86_SUB_imm_to_acc, // Opcode x86 subtraction immediate to accumulator
    input  logic              i_opcode_x86_PUSH_reg_mem_and_reg, // Opcode x86 push register memory and register
    input  logic              i_opcode_x86_TEST_reg_mem_and_reg, // Opcode x86 test register memory and register
    input  logic              i_opcode_x86_TEST_imm_and_reg_mem, // Opcode x86 test immediate and register memory
    input  logic              i_opcode_x86_TEST,                            // imm_and_acc
    input  logic              i_opcode_x86_UD0,                             // undefined_instruction
    input  logic              i_opcode_x86_UD1,                             // undefined_instruction
    input  logic              i_opcode_x86_UD2,                             // undefined_instruction
    input  logic              i_opcode_x86_VERR,                            // verify_a_segment_for_reading
    input  logic              i_opcode_x86_VERW,                            // verify_a_segment_for_writing
    input  logic              i_opcode_x86_WAIT,                            // wait
    input  logic              i_opcode_x86_WBINVD,                          // writeback_and_invalidate_data_cache
    input  logic              i_opcode_x86_WRMSR,                           // write_to_model_specific_register
    input  logic              i_opcode_x86_XADD,                            // exchange_and_add
    input  logic              i_opcode_x86_XCHG_reg_mem_with_reg, // Opcode x86 xchg register memory with register
    input  logic              i_opcode_x86_XCHG_reg_with_acc_short, // Opcode x86 xchg register with accumulator short
    input  logic              i_opcode_x86_XLAT,                            // table_look_up_translation
    input  logic              i_opcode_x86_XOR_reg_to_reg_mem, // Opcode x86 xor register to register memory
    input  logic              i_opcode_x86_XOR_reg_mem_to_reg, // Opcode x86 xor register memory to register
    input  logic              i_opcode_x86_XOR_imm_to_reg_mem, // Opcode x86 xor immediate to register memory
    input  logic              i_opcode_x86_XOR_imm_to_acc, // Opcode x86 xor immediate to accumulator
    output logic [3: 0]       o_tttn, // Tttn
    output logic              o_gpr_reg_index_valid, // Indicates a valid general-purpose register register index transfer
    output logic [2: 0]       o_gpr_reg_index, // General-purpose register register index
    output logic              o_seg_reg_index_valid, // Indicates a valid segment register index transfer
    output logic [2: 0]       o_seg_reg_index, // Segment register index
    output logic              o_w_valid, // Indicates a valid write transfer
    output logic              o_w, // Write
    output logic              o_s_valid, // Indicates a valid s transfer
    output logic              o_s, // S
    output logic [2: 0]       o_eee, // Eee
    output logic              o_modrm_present, // Modrm present
    output logic [1: 0]       o_mod, // Mod
    output logic [2: 0]       o_rm, // Rm
    output logic              o_imm_size_full, // Immediate size full
    output logic              o_imm_size_16b, // Immediate size 16b
    output logic              o_imm_size_8b, // Immediate size 8b
    output logic              o_imm_present, // Immediate present
    output logic              o_disp_size_full, // Displacement size full
    output logic              o_disp_size_8b, // Displacement size 8b
    output logic              o_disp_present, // Displacement present
    output logic              o_opcode_byte_1, // Opcode byte 1
    output logic              o_opcode_byte_2, // Opcode byte 2
    output logic              o_opcode_byte_3, // Opcode byte 3
    output logic              o_decode_error // Decode error
);

    // Field decode: expand tttn/reg/ModRM positions and immediate/displacement sizes into downstream controls based on the hit opcode
    // The following combinational logic selects the source byte of each field and whether ModRM/immediate/displacement are present, based on the hit opcode
    // No independent field error is generated; a zero placeholder avoids UNDRIVEN and feeds upstream OR aggregation
    assign o_decode_error = 1'b0;

    wire logic tttn_at_0_3_0 =
        i_opcode_x86_Jcc_short |
        1'b0;
    wire logic tttn_at_1_3_0 =
        i_opcode_x86_SETcc |
        i_opcode_x86_SHLD_reg_mem_by_imm |
        i_opcode_x86_SHLD_reg_mem_by_CL |
        i_opcode_x86_SHRD_reg_mem_by_imm |
        i_opcode_x86_Jcc_near |
        i_opcode_x86_CMOVcc |
        1'b0;
    // Short Jcc: 7t → tttn in opcode[3:0]; near Jcc/SETcc: 0F 8t/9t → byte1[3:0]
    assign o_tttn = tttn_at_1_3_0 ? i_instruction[1][ 3: 0] :
                    tttn_at_0_3_0 ? i_instruction[0][ 3: 0] : 4'b0000;

    wire logic sreg3_at_1_5_3    =
        i_opcode_x86_MOV_reg_mem_to_sreg |
        i_opcode_x86_MOV_sreg_to_reg_mem |
        i_opcode_x86_POP_sreg_3 |
        i_opcode_x86_PUSH_sreg_3 |
        1'b0;
    wire logic sreg2_at_0_4_3    =
        i_opcode_x86_POP_sreg_2 |
        i_opcode_x86_PUSH_sreg_2 |
        1'b0;
    assign o_seg_reg_index_valid =
        sreg3_at_1_5_3 |
        sreg2_at_0_4_3 |
        1'b0;
    // Segment register field: 2-bit or 3-bit encoding depending on opcode layout
    assign o_seg_reg_index =
        sreg3_at_1_5_3 ? i_instruction[1][ 5: 3] :
        sreg2_at_0_4_3 ? {1'b0, i_instruction[0][ 4: 3]} :
        3'b0;

    wire logic reg_1_at_0_2_0    =
        i_opcode_x86_DEC_reg |
        i_opcode_x86_INC_reg |
        i_opcode_x86_MOV_imm_to_reg |
        i_opcode_x86_POP_reg |
        i_opcode_x86_PUSH_reg |
        i_opcode_x86_XCHG_reg_with_acc_short |
        1'b0;
    wire logic reg_1_at_1_5_3    =
        i_opcode_x86_ADC_reg_to_reg_mem |
        i_opcode_x86_ADC_reg_mem_to_reg |
        i_opcode_x86_ADD_reg_to_reg_mem |
        i_opcode_x86_ADD_reg_mem_to_reg |
        i_opcode_x86_AND_reg_to_reg_mem |
        i_opcode_x86_AND_reg_mem_to_reg |
        i_opcode_x86_TEST_reg_mem_and_reg |
        1'b0;
    wire logic reg_1_at_1_2_0    =
        i_opcode_x86_BSWAP |
        1'b0;
    wire logic reg_1_at_2_2_0    =
        i_opcode_x86_MOV_CR_from_reg |
        i_opcode_x86_MOV_reg_from_CR |
        i_opcode_x86_MOV_DR_from_reg |
        i_opcode_x86_MOV_reg_from_DR |
        i_opcode_x86_MOV_TR_from_reg |
        i_opcode_x86_MOV_reg_from_TR |
        1'b0;
    assign o_gpr_reg_index_valid =
        reg_1_at_0_2_0 |
        reg_1_at_1_5_3 |
        reg_1_at_1_2_0 |
        reg_1_at_2_2_0 |
        1'b0;
    // General-purpose register number: may reside in different opcode byte bit fields
    assign o_gpr_reg_index =
        reg_1_at_0_2_0 ? i_instruction[0][ 2: 0] :
        reg_1_at_1_5_3 ? i_instruction[1][ 5: 3] :
        reg_1_at_1_2_0 ? i_instruction[1][ 2: 0] :
        reg_1_at_2_2_0 ? i_instruction[2][ 2: 0] :
        3'b000;

    wire logic w_at_0_0 =
        i_opcode_x86_ADC_reg_to_reg_mem |
        i_opcode_x86_ADC_reg_mem_to_reg |
        i_opcode_x86_ADC_imm_to_reg_mem |
        i_opcode_x86_ADC_imm_to_acc |
        i_opcode_x86_ADD_reg_to_reg_mem |
        i_opcode_x86_ADD_reg_mem_to_reg |
        i_opcode_x86_ADD_imm_to_reg_mem |
        i_opcode_x86_ADD_imm_to_acc |
        i_opcode_x86_AND_reg_to_reg_mem |
        i_opcode_x86_AND_reg_mem_to_reg |
        i_opcode_x86_AND_imm_to_reg_mem |
        i_opcode_x86_AND_imm_to_acc |
        i_opcode_x86_CMP_mem_with_reg |
        i_opcode_x86_CMP_reg_with_mem |
        i_opcode_x86_CMP_imm_with_reg_mem |
        i_opcode_x86_CMP |
        i_opcode_x86_DEC_reg_mem |
        i_opcode_x86_DIV_acc_by_reg_mem |
        i_opcode_x86_IDIV_acc_by_reg_mem |
        i_opcode_x86_IMUL_acc_with_reg_mem |
        i_opcode_x86_IN_port_fixed |
        i_opcode_x86_IN_port_variable |
        i_opcode_x86_INC_reg_mem |
        i_opcode_x86_LODS |
        i_opcode_x86_MOV_reg_to_reg_mem |
        i_opcode_x86_MOV_reg_mem_to_reg |
        i_opcode_x86_MOV_imm_to_reg_mem |
        i_opcode_x86_MOV_mem_to_acc |
        i_opcode_x86_MOV_acc_to_mem |
        i_opcode_x86_MOVS |
        i_opcode_x86_MUL_acc_with_reg_mem |
        i_opcode_x86_NEG |
        i_opcode_x86_NOT |
        i_opcode_x86_OR_reg_to_reg_mem |
        i_opcode_x86_OR_reg_mem_to_reg |
        i_opcode_x86_OR_imm_to_reg_mem |
        i_opcode_x86_OR_imm_to_acc |
        i_opcode_x86_OUT_port_fixed |
        i_opcode_x86_OUT_port_variable |
        i_opcode_x86_OUTS |
        i_opcode_x86_RCL_reg_mem_by_1 |
        i_opcode_x86_RCL_reg_mem_by_CL |
        i_opcode_x86_RCL_reg_mem_by_imm |
        i_opcode_x86_RCR_reg_mem_by_1 |
        i_opcode_x86_RCR_reg_mem_by_CL |
        i_opcode_x86_RCR_reg_mem_by_imm |
        i_opcode_x86_ROL_reg_mem_by_1 |
        i_opcode_x86_ROL_reg_mem_by_CL |
        i_opcode_x86_ROL_reg_mem_by_imm |
        i_opcode_x86_ROR_reg_mem_by_1 |
        i_opcode_x86_ROR_reg_mem_by_CL |
        i_opcode_x86_ROR_reg_mem_by_imm |
        i_opcode_x86_SAR_reg_mem_by_1 |
        i_opcode_x86_SAR_reg_mem_by_CL |
        i_opcode_x86_SAR_reg_mem_by_imm |
        i_opcode_x86_SBB_reg_to_reg_mem |
        i_opcode_x86_SBB_reg_mem_to_reg |
        i_opcode_x86_SBB_imm_to_reg_mem |
        i_opcode_x86_SBB_imm_to_acc |
        i_opcode_x86_SCAS |
        i_opcode_x86_SHL_reg_mem_by_1 |
        i_opcode_x86_SHL_reg_mem_by_CL |
        i_opcode_x86_SHL_reg_mem_by_imm |
        i_opcode_x86_SHR_reg_mem_by_1 |
        i_opcode_x86_SHR_reg_mem_by_CL |
        i_opcode_x86_SHR_reg_mem_by_imm |
        i_opcode_x86_STOS |
        i_opcode_x86_SUB_reg_to_reg_mem |
        i_opcode_x86_SUB_reg_mem_to_reg |
        i_opcode_x86_SUB_imm_to_reg_mem |
        i_opcode_x86_SUB_imm_to_acc |
        i_opcode_x86_PUSH_reg_mem_and_reg |
        i_opcode_x86_TEST_reg_mem_and_reg |
        i_opcode_x86_TEST_imm_and_reg_mem |
        i_opcode_x86_TEST |
        i_opcode_x86_XCHG_reg_mem_with_reg |
        i_opcode_x86_XOR_reg_to_reg_mem |
        i_opcode_x86_XOR_reg_mem_to_reg |
        i_opcode_x86_XOR_imm_to_reg_mem |
        i_opcode_x86_XOR_imm_to_acc |
        1'b0;
    wire logic w_at_0_3 =
        i_opcode_x86_MOV_imm_to_reg |
        1'b0;
    wire logic w_at_1_0 =
        i_opcode_x86_CMPXCHG |
        i_opcode_x86_MOVSX_reg_mem_to_reg |
        i_opcode_x86_MOVZX_reg_mem_to_reg |
        i_opcode_x86_XADD |
        1'b0;
    assign o_w_valid    =
        w_at_0_0 |
        w_at_0_3 |
        w_at_1_0 |
        1'b0;
    // W bit: operand-size hint (taken from different bytes when present)
    assign o_w =
        w_at_0_0 ? i_instruction[0][0] :
        w_at_0_3 ? i_instruction[0][3] :
        w_at_1_0 ? i_instruction[1][0] :
        1'b0;

    wire logic s_at_0_1 =
        i_opcode_x86_ADC_imm_to_reg_mem |
        i_opcode_x86_ADD_imm_to_reg_mem |
        i_opcode_x86_AND_imm_to_reg_mem |
        i_opcode_x86_CMP_imm_with_reg_mem |
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg |
        i_opcode_x86_OR_imm_to_reg_mem |
        i_opcode_x86_PUSH_imm |
        i_opcode_x86_SBB_imm_to_reg_mem |
        i_opcode_x86_SUB_imm_to_reg_mem |
        i_opcode_x86_XOR_imm_to_reg_mem |
        1'b0;
    assign o_s_valid    =
        s_at_0_1 |
        1'b0;
    // S bit: immediate sign-extension control (taken from the opcode byte when present)
    assign o_s =
        s_at_0_1 ? i_instruction[0][1] :
        1'b0;

    assign o_modrm_present =
        i_opcode_x86_ADC_reg_to_reg_mem |
        i_opcode_x86_ADC_reg_mem_to_reg |
        i_opcode_x86_ADC_imm_to_reg_mem |
        i_opcode_x86_ADD_reg_to_reg_mem |
        i_opcode_x86_ADD_reg_mem_to_reg |
        i_opcode_x86_ADD_imm_to_reg_mem |
        i_opcode_x86_AND_reg_to_reg_mem |
        i_opcode_x86_AND_reg_mem_to_reg |
        i_opcode_x86_AND_imm_to_reg_mem |
        i_opcode_x86_ARPL |
        i_opcode_x86_BOUND |
        i_opcode_x86_BSF |
        i_opcode_x86_BSR |
        i_opcode_x86_BT_reg_mem_with_imm |
        i_opcode_x86_BT_reg_mem_with_reg |
        i_opcode_x86_BTC_reg_mem_with_imm |
        i_opcode_x86_BTC_reg_mem_with_reg |
        i_opcode_x86_BTR_reg_mem_with_imm |
        i_opcode_x86_BTR_reg_mem_with_reg |
        i_opcode_x86_BTS_reg_mem_with_imm |
        i_opcode_x86_BTS_reg_mem_with_reg |
        i_opcode_x86_CALL_in_same_segment_indirect |
        i_opcode_x86_CALL_in_other_segment_indirect |
        i_opcode_x86_CMP_mem_with_reg |
        i_opcode_x86_CMP_reg_with_mem |
        i_opcode_x86_CMP_imm_with_reg_mem |
        i_opcode_x86_CMPXCHG |
        i_opcode_x86_DEC_reg_mem |
        i_opcode_x86_DIV_acc_by_reg_mem |
        i_opcode_x86_IDIV_acc_by_reg_mem |
        i_opcode_x86_IMUL_acc_with_reg_mem |
        i_opcode_x86_IMUL_reg_with_reg_mem |
        i_opcode_x86_INC_reg_mem |
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg |
        i_opcode_x86_INVLPG |
        i_opcode_x86_INVPCID |
        i_opcode_x86_JMP_to_same_segment_indirect |
        i_opcode_x86_JMP_to_other_segment_indirect |
        i_opcode_x86_LAR |
        i_opcode_x86_LDS |
        i_opcode_x86_LEA |
        i_opcode_x86_LES |
        i_opcode_x86_LFS |
        i_opcode_x86_LGDT |
        i_opcode_x86_LGS |
        i_opcode_x86_LIDT |
        i_opcode_x86_LLDT |
        i_opcode_x86_LMSW |
        i_opcode_x86_LSL |
        i_opcode_x86_LSS |
        i_opcode_x86_LTR |
        i_opcode_x86_MOV_reg_to_reg_mem |
        i_opcode_x86_MOV_reg_mem_to_reg |
        i_opcode_x86_MOV_imm_to_reg_mem |
        i_opcode_x86_MOV_CR_from_reg |
        i_opcode_x86_MOV_reg_from_CR |
        i_opcode_x86_MOV_DR_from_reg |
        i_opcode_x86_MOV_reg_from_DR |
        i_opcode_x86_MOV_TR_from_reg |
        i_opcode_x86_MOV_reg_from_TR |
        i_opcode_x86_MOV_reg_mem_to_sreg |
        i_opcode_x86_MOV_sreg_to_reg_mem |
        i_opcode_x86_MOVBE_reg_mem_to_reg |
        i_opcode_x86_MOVBE_reg_to_reg_mem |
        i_opcode_x86_MOVSX_reg_mem_to_reg |
        i_opcode_x86_MOVZX_reg_mem_to_reg |
        i_opcode_x86_MUL_acc_with_reg_mem |
        i_opcode_x86_NEG |
        i_opcode_x86_NOP_multibyte |
        i_opcode_x86_NOT |
        i_opcode_x86_OR_reg_to_reg_mem |
        i_opcode_x86_OR_reg_mem_to_reg |
        i_opcode_x86_OR_imm_to_reg_mem |
        i_opcode_x86_POP_reg_mem |
        i_opcode_x86_PUSH_reg_mem |
        i_opcode_x86_RCL_reg_mem_by_1 |
        i_opcode_x86_RCL_reg_mem_by_CL |
        i_opcode_x86_RCL_reg_mem_by_imm |
        i_opcode_x86_RCR_reg_mem_by_1 |
        i_opcode_x86_RCR_reg_mem_by_CL |
        i_opcode_x86_RCR_reg_mem_by_imm |
        i_opcode_x86_ROL_reg_mem_by_1 |
        i_opcode_x86_ROL_reg_mem_by_CL |
        i_opcode_x86_ROL_reg_mem_by_imm |
        i_opcode_x86_ROR_reg_mem_by_1 |
        i_opcode_x86_ROR_reg_mem_by_CL |
        i_opcode_x86_ROR_reg_mem_by_imm |
        i_opcode_x86_SAR_reg_mem_by_1 |
        i_opcode_x86_SAR_reg_mem_by_CL |
        i_opcode_x86_SAR_reg_mem_by_imm |
        i_opcode_x86_SBB_reg_to_reg_mem |
        i_opcode_x86_SBB_reg_mem_to_reg |
        i_opcode_x86_SBB_imm_to_reg_mem |
        i_opcode_x86_SETcc |
        i_opcode_x86_SHL_reg_mem_by_1 |
        i_opcode_x86_SHL_reg_mem_by_CL |
        i_opcode_x86_SHL_reg_mem_by_imm |
        i_opcode_x86_SHLD_reg_mem_by_imm |
        i_opcode_x86_SHLD_reg_mem_by_CL |
        i_opcode_x86_SHR_reg_mem_by_1 |
        i_opcode_x86_SHR_reg_mem_by_CL |
        i_opcode_x86_SHR_reg_mem_by_imm |
        i_opcode_x86_SHRD_reg_mem_by_imm |
        i_opcode_x86_SHRD_reg_mem_by_CL |
        i_opcode_x86_SIDT |
        i_opcode_x86_SLDT |
        i_opcode_x86_SMSW |
        i_opcode_x86_STR |
        i_opcode_x86_SUB_reg_to_reg_mem |
        i_opcode_x86_SUB_reg_mem_to_reg |
        i_opcode_x86_SUB_imm_to_reg_mem |
        i_opcode_x86_PUSH_reg_mem_and_reg |
        i_opcode_x86_TEST_reg_mem_and_reg |
        i_opcode_x86_TEST_imm_and_reg_mem |
        i_opcode_x86_VERR |
        i_opcode_x86_VERW |
        i_opcode_x86_XADD |
        i_opcode_x86_XCHG_reg_mem_with_reg |
        i_opcode_x86_XOR_reg_to_reg_mem |
        i_opcode_x86_XOR_reg_mem_to_reg |
        i_opcode_x86_XOR_imm_to_reg_mem |
        i_opcode_ext_modrm |
        1'b0;
    wire logic [ 7: 0] mod_rm_instruction = o_opcode_byte_1 ? i_instruction[1] :
                                            o_opcode_byte_2 ? i_instruction[2] :
                                            o_opcode_byte_3 ? i_instruction[3] :
                                                              8'b0;
    assign {o_mod, o_rm} = {mod_rm_instruction[ 7: 6], mod_rm_instruction[ 2: 0]};
    assign o_eee         = o_modrm_present ? mod_rm_instruction[ 5: 3] : 3'b0;
    // Raw ModR/M byte: offset depends on whether the primary opcode is 1, 2, or 3 bytes

    wire logic unsigned_full_offset_selector_is_present =
        i_opcode_x86_CALL_in_other_segment_direct |
        i_opcode_x86_JMP_to_other_segment_direct |
        1'b0;

    assign o_imm_size_full =
        i_opcode_x86_ADC_imm_to_reg_mem |
        i_opcode_x86_ADC_imm_to_acc |
        i_opcode_x86_ADD_imm_to_reg_mem |
        i_opcode_x86_ADD_imm_to_acc |
        i_opcode_x86_AND_imm_to_reg_mem |
        i_opcode_x86_AND_imm_to_acc |
        i_opcode_x86_CMP_imm_with_reg_mem |
        i_opcode_x86_CMP |
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg |
        i_opcode_x86_MOV_imm_to_reg_mem |
        i_opcode_x86_MOV_imm_to_reg |
        i_opcode_x86_OR_imm_to_reg_mem |
        i_opcode_x86_OR_imm_to_acc |
        i_opcode_x86_PUSH_imm |
        i_opcode_x86_SBB_imm_to_reg_mem |
        i_opcode_x86_SBB_imm_to_acc |
        i_opcode_x86_SUB_imm_to_reg_mem |
        i_opcode_x86_SUB_imm_to_acc |
        i_opcode_x86_TEST_imm_and_reg_mem |
        i_opcode_x86_TEST |
        i_opcode_x86_XOR_imm_to_reg_mem |
        i_opcode_x86_XOR_imm_to_acc |
        1'b0;
    assign o_imm_size_16b  =
        i_opcode_x86_RET_near_imm |
        i_opcode_x86_RET_far_imm |
        unsigned_full_offset_selector_is_present |
        1'b0;
    assign o_imm_size_8b   =
        i_opcode_x86_SHLD_reg_mem_by_imm |
        i_opcode_x86_BT_reg_mem_with_imm |
        i_opcode_x86_BTC_reg_mem_with_imm |
        i_opcode_x86_BTR_reg_mem_with_imm |
        i_opcode_x86_BTS_reg_mem_with_imm |
        i_opcode_x86_ENTER |
        i_opcode_x86_IN_port_fixed |
        i_opcode_x86_OUT_port_fixed |
        i_opcode_x86_INT_n |
        i_opcode_x86_RCL_reg_mem_by_imm |
        i_opcode_x86_RCR_reg_mem_by_imm |
        i_opcode_x86_ROL_reg_mem_by_imm |
        i_opcode_x86_ROR_reg_mem_by_imm |
        i_opcode_x86_SAR_reg_mem_by_imm |
        i_opcode_x86_SHL_reg_mem_by_imm |
        i_opcode_x86_SHR_reg_mem_by_imm |
        i_opcode_x86_SHRD_reg_mem_by_imm |
        i_opcode_ext_imm8 |
        1'b0;
    assign o_imm_present   =
        o_imm_size_full |
        o_imm_size_16b |
        o_imm_size_8b |
        1'b0;

    assign o_disp_size_full =
        i_opcode_x86_CALL_in_same_segment_direct |
        i_opcode_x86_Jcc_near |
        i_opcode_x86_JMP_to_same_segment_direct |
        i_opcode_x86_ENTER |
        i_opcode_x86_MOV_mem_to_acc |
        i_opcode_x86_MOV_acc_to_mem |
        unsigned_full_offset_selector_is_present |
        1'b0;
    assign o_disp_size_8b   =
        i_opcode_x86_Jcc_short |
        i_opcode_x86_JCXZ |
        i_opcode_x86_JMP_to_same_segment_short |
        i_opcode_x86_LOOP |
        i_opcode_x86_LOOPZ |
        i_opcode_x86_LOOPNZ |
        1'b0;
    assign o_disp_present   =
        o_disp_size_full |
        o_disp_size_8b |
        1'b0;

    // i_opcode_x86_ADC_reg_to_reg_mem |
    // i_opcode_x86_ADC_reg_mem_to_reg |
    // i_opcode_x86_ADC_imm_to_reg_mem |
    // i_opcode_x86_ADC_imm_to_acc |
    // i_opcode_x86_ADD_reg_to_reg_mem |
    // i_opcode_x86_ADD_reg_mem_to_reg |
    // i_opcode_x86_ADD_imm_to_reg_mem |
    // i_opcode_x86_ADD_imm_to_acc |
    // i_opcode_x86_AND_reg_to_reg_mem |
    // i_opcode_x86_AND_reg_mem_to_reg |
    // i_opcode_x86_AND_imm_to_reg_mem |
    // i_opcode_x86_AND_imm_to_acc |
    // i_opcode_x86_ARPL_adjust_RPL_field_of_selector |
    // i_opcode_x86_BOUND_check_array_against_bounds |
    // i_opcode_x86_BSWAP_byte_swap |
    // i_opcode_x86_CALL_in_same_segment_direct |
    // i_opcode_x86_CALL_in_same_segment_indirect |
    // i_opcode_x86_CALL_in_other_segment_direct |
    // i_opcode_x86_CALL_in_other_segment_indirect |
    // i_opcode_x86_CBW_convert_byte_to_word |
    // i_opcode_x86_CDQ_convert_double_word_to_quad_word |
    // i_opcode_x86_CLC_carry |
    // i_opcode_x86_CLD_dir |
    // i_opcode_x86_CLI_int_en |
    // i_opcode_x86_CMC_carry |
    // i_opcode_x86_CMP_mem_with_reg |
    // i_opcode_x86_CMP_reg_with_mem |
    // i_opcode_x86_CMP_imm_with_reg_mem |
    // i_opcode_x86_CMP_imm_with_acc |
    // i_opcode_x86_CMPS_compare_string_operands |
    // i_opcode_x86_CWD_convert_word_to_double |
    // i_opcode_x86_CWDE_convert_word_to_double |
    // i_opcode_x86_DAA_decimal_adjust_AL_after_add |
    // i_opcode_x86_DAS_decimal_adjust_AL_after_sub |
    // i_opcode_x86_DEC_reg_mem |
    // i_opcode_x86_DEC_reg |
    // i_opcode_x86_DIV_acc_by_reg_mem |
    // i_opcode_x86_HLT_halt |
    // i_opcode_x86_IDIV_acc_by_reg_mem |
    // i_opcode_x86_IMUL_acc_with_reg_mem |
    // i_opcode_x86_IN_port_fixed |
    // i_opcode_x86_IN_port_variable |
    // i_opcode_x86_INC_reg_mem |
    // i_opcode_x86_INC_reg |
    // i_opcode_x86_INS_input_from_DX_port |
    // i_opcode_x86_INT_interrupt_type_n |
    // i_opcode_x86_INT_interrupt_type_3 |
    // i_opcode_x86_INT_interrupt_type_4 |
    // i_opcode_x86_IRET_interrupt_return |
    // i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp |
    // i_opcode_x86_JCXZ_jump_on_CX_zero |
    // i_opcode_x86_JMP_to_same_segment_short |
    // i_opcode_x86_JMP_to_same_segment_direct |
    // i_opcode_x86_JMP_to_same_segment_indirect |
    // i_opcode_x86_JMP_to_other_segment_direct |
    // i_opcode_x86_JMP_to_other_segment_indirect |
    // i_opcode_x86_LAHF_load_flags_to_ah |
    // i_opcode_x86_LDS_load_pointer_to_DS |
    // i_opcode_x86_LEA_load_effective_address_to_reg |
    // i_opcode_x86_LES_load_pointer_to_ES |
    // i_opcode_x86_LEAVE_high_level_procedure_exit |
    // i_opcode_x86_LODS_load_string_operand |
    // i_opcode_x86_LOOP_count |
    // i_opcode_x86_LOOPZ_count_while_zero |
    // i_opcode_x86_LOOPNZ_count_while_not_zero |
    // i_opcode_x86_MOV_reg_to_reg_mem |
    // i_opcode_x86_MOV_reg_mem_to_reg |
    // i_opcode_x86_MOV_imm_to_reg_mem |
    // i_opcode_x86_MOV_imm_to_reg |
    // i_opcode_x86_MOV_mem_to_acc |
    // i_opcode_x86_MOV_acc_to_mem |
    // i_opcode_x86_MOV_reg_mem_to_sreg |
    // i_opcode_x86_MOV_sreg_to_reg_mem |
    // i_opcode_x86_MOVS_move_data_from_string_to_string |
    // i_opcode_x86_MUL_acc_with_reg_mem |
    // i_opcode_x86_NEG_two_s_complement_negation |
    // i_opcode_x86_NOP_no_operation |
    // i_opcode_x86_NOT_one_s_complement_negation |
    // i_opcode_x86_OR_reg_to_reg_mem |
    // i_opcode_x86_OR_reg_mem_to_reg |
    // i_opcode_x86_OR_imm_to_reg_mem |
    // i_opcode_x86_OUT_port_fixed |
    // i_opcode_x86_OUT_port_variable |
    // i_opcode_x86_OUTS_output_string |
    // i_opcode_x86_POP_reg_mem |
    // i_opcode_x86_POP_reg |
    // i_opcode_x86_POP_sreg_2 |
    // i_opcode_x86_POPA_popa_gpr |
    // i_opcode_x86_POPF_popf_flags |
    // i_opcode_x86_PUSH_reg_mem |
    // i_opcode_x86_PUSH_reg |
    // i_opcode_x86_PUSH_sreg_2 |
    // i_opcode_x86_PUSH_imm |
    // i_opcode_x86_PUSH_pusha_gpr |
    // i_opcode_x86_PUSHF_pushf_flags |
    // i_opcode_x86_RCL_reg_mem_by_1 |
    // i_opcode_x86_RCL_reg_mem_by_CL |
    // i_opcode_x86_RCL_reg_mem_by_imm |
    // i_opcode_x86_RCR_reg_mem_by_1 |
    // i_opcode_x86_RCR_reg_mem_by_CL |
    // i_opcode_x86_RCR_reg_mem_by_imm |
    // i_opcode_x86_RET_ret_near |
    // i_opcode_x86_RET_ret_near_imm |
    // i_opcode_x86_RET_ret_far |
    // i_opcode_x86_RET_ret_far_imm |
    // i_opcode_x86_ROL_reg_mem_by_1 |
    // i_opcode_x86_ROL_reg_mem_by_CL |
    // i_opcode_x86_ROL_reg_mem_by_imm |
    // i_opcode_x86_ROR_reg_mem_by_1 |
    // i_opcode_x86_ROR_reg_mem_by_CL |
    // i_opcode_x86_ROR_reg_mem_by_imm |
    // i_opcode_x86_SAHF_store_ah_to_flags |
    // i_opcode_x86_SAR_reg_mem_by_1 |
    // i_opcode_x86_SAR_reg_mem_by_CL |
    // i_opcode_x86_SAR_reg_mem_by_imm |
    // i_opcode_x86_SBB_reg_to_reg_mem |
    // i_opcode_x86_SBB_reg_mem_to_reg |
    // i_opcode_x86_SBB_imm_to_reg_mem |
    // i_opcode_x86_SBB_imm_to_acc |
    // i_opcode_x86_SCAS_scan_string |
    // i_opcode_x86_SHR_reg_mem_by_1 |
    // i_opcode_x86_SHR_reg_mem_by_CL |
    // i_opcode_x86_SHR_reg_mem_by_imm |
    // i_opcode_x86_STC_set_carry_flag |
    // i_opcode_x86_STD_set_direction_flag |
    // i_opcode_x86_STI_set_interrupt_enable_flag |
    // i_opcode_x86_STOS_store_string_data |
    // i_opcode_x86_SUB_reg_to_reg_mem |
    // i_opcode_x86_SUB_reg_mem_to_reg |
    // i_opcode_x86_SUB_imm_to_reg_mem |
    // i_opcode_x86_SUB_imm_to_acc |
    // i_opcode_x86_PUSH_reg_mem_and_reg |
    // i_opcode_x86_TEST_imm_and_reg_mem |
    // i_opcode_x86_TEST_imm_and_acc |
    // i_opcode_x86_WAIT_wait |
    // i_opcode_x86_XCHG_reg_mem_with_reg |
    // i_opcode_x86_XCHG_reg_with_acc_short |
    // i_opcode_x86_XLAT_table_look_up_translation |
    // i_opcode_x86_XOR_reg_to_reg_mem |
    // i_opcode_x86_XOR_reg_mem_to_reg |
    // i_opcode_x86_XOR_imm_to_reg_mem |
    // i_opcode_x86_XOR_imm_to_acc |
    // i_opcode_x86_BSF_bit_scan_forward |
    // i_opcode_x86_BSR_bit_scan_reverse |
    // i_opcode_x86_BT_reg_mem_with_imm |
    // i_opcode_x86_BT_reg_mem_with_reg |
    // i_opcode_x86_BTC_reg_mem_with_imm |
    // i_opcode_x86_BTC_reg_mem_with_reg |
    // i_opcode_x86_BTR_reg_mem_with_imm |
    // i_opcode_x86_BTR_reg_mem_with_reg |
    // i_opcode_x86_BTS_reg_mem_with_imm |
    // i_opcode_x86_BTS_reg_mem_with_reg |
    // i_opcode_x86_CLTS_clear_task_switched_flag |
    // i_opcode_x86_CMPXCHG_compare_and_exchange |
    // i_opcode_x86_CPUID_CPU_identification |
    // i_opcode_x86_IMUL_reg_with_reg_mem |
    // i_opcode_x86_INVD_invalidate_cache |
    // i_opcode_x86_INVLPG_invalidate_TLB_entry |
    // i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp |
    // i_opcode_x86_LAR_load_access_rights_byte |
    // i_opcode_x86_LES_load_pointer_to_ES |
    // i_opcode_x86_LFS_load_pointer_to_FS |
    // i_opcode_x86_LGDT_load_global_descriptor_table_reg |
    // i_opcode_x86_LGS_load_pointer_to_GS |
    // i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg |
    // i_opcode_x86_LLDT_load_local_descriptor_table_reg |
    // i_opcode_x86_LMSW_load_status_word |
    // i_opcode_x86_LSL_load_segment_limit |
    // i_opcode_x86_LSS_load_pointer_to_SS |
    // i_opcode_x86_LTR_load_task_register |
    // i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg |
    // i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg |
    // i_opcode_x86_NOP_no_operation_multi_byte |
    // i_opcode_x86_POP_sreg_3 |
    // i_opcode_x86_PUSH_sreg_3 |
    // i_opcode_x86_RDMSR_read_from_model_specific_reg |
    // i_opcode_x86_RDPMC_read_performance_monitoring_counters |
    // i_opcode_x86_RDTSC_read_time_stamp_counter |
    // i_opcode_x86_RSM_resume_from_system_management_mode |
    // i_opcode_x86_SETcc_byte_set_on_condition |
    // i_opcode_x86_SHLD_reg_mem_by_imm |
    // i_opcode_x86_SHLD_reg_mem_by_CL |
    // i_opcode_x86_SHRD_reg_mem_by_imm |
    // i_opcode_x86_SHRD_reg_mem_by_CL |
    // i_opcode_x86_SIDT_store_interrupt_descriptor_table_register |
    // i_opcode_x86_SLDT_store_local_descriptor_table_register |
    // i_opcode_x86_SMSW_store_machine_status_word |
    // i_opcode_x86_STR_store_task_register |
    // i_opcode_x86_UD0_undefined_instruction |
    // i_opcode_x86_UD1_undefined_instruction |
    // i_opcode_x86_UD2_undefined_instruction |
    // i_opcode_x86_VERR_verify_a_segment_for_reading |
    // i_opcode_x86_VERW_verify_a_segment_for_writing |
    // i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache |
    // i_opcode_x86_WRMSR_write_to_model_specific_register |
    // i_opcode_x86_XADD_exchange_and_add |
    // i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size |
    // i_opcode_x86_MOV_CR_from_reg |
    // i_opcode_x86_MOV_reg_from_CR |
    // i_opcode_x86_MOV_DR_from_reg |
    // i_opcode_x86_MOV_reg_from_DR |
    // i_opcode_x86_MOV_TR_from_reg |
    // i_opcode_x86_MOV_reg_from_TR |
    // i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg |
    // i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem |
    // i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id |

    assign o_opcode_byte_1 =
        (i_opcode_ext_modrm & ~i_opcode_ext_2byte) |
        i_opcode_x86_AAA     |
        i_opcode_x86_AAS     |
        i_opcode_x86_ADC_reg_to_reg_mem             |
        i_opcode_x86_ADC_reg_mem_to_reg             |
        i_opcode_x86_ADC_imm_to_reg_mem             |
        i_opcode_x86_ADC_imm_to_acc                 |
        i_opcode_x86_ADD_reg_to_reg_mem             |
        i_opcode_x86_ADD_reg_mem_to_reg             |
        i_opcode_x86_ADD_imm_to_reg_mem             |
        i_opcode_x86_ADD_imm_to_acc                 |
        i_opcode_x86_AND_reg_to_reg_mem             |
        i_opcode_x86_AND_reg_mem_to_reg             |
        i_opcode_x86_AND_imm_to_reg_mem             |
        i_opcode_x86_AND_imm_to_acc                 |
        i_opcode_x86_ARPL |
        i_opcode_x86_BOUND |
        i_opcode_x86_CALL_in_same_segment_direct     |
        i_opcode_x86_CALL_in_same_segment_indirect   |
        i_opcode_x86_CALL_in_other_segment_direct    |
        i_opcode_x86_CALL_in_other_segment_indirect  |
        i_opcode_x86_CBW        |
        i_opcode_x86_CDQ |
        i_opcode_x86_CLC            |
        i_opcode_x86_CLD        |
        i_opcode_x86_CLI |
        i_opcode_x86_CMC       |
        i_opcode_x86_CMP_mem_with_reg                |
        i_opcode_x86_CMP_reg_with_mem                |
        i_opcode_x86_CMP_imm_with_reg_mem            |
        i_opcode_x86_CMP                  |
        i_opcode_x86_CMPS    |
        i_opcode_x86_CWD      |
        i_opcode_x86_CWDE     |
        i_opcode_x86_DAA |
        i_opcode_x86_DAS |
        i_opcode_x86_DEC_reg_mem                     |
        i_opcode_x86_DEC_reg                         |
        i_opcode_x86_DIV_acc_by_reg_mem              |
        i_opcode_x86_ENTER           |
        i_opcode_x86_HLT                        |
        i_opcode_x86_IDIV_acc_by_reg_mem             |
        i_opcode_x86_IMUL_acc_with_reg_mem           |
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg    |
        i_opcode_x86_IN_port_fixed                   |
        i_opcode_x86_IN_port_variable                |
        i_opcode_x86_INC_reg_mem                         |
        i_opcode_x86_INC_reg                         |
        i_opcode_x86_INS          |
        i_opcode_x86_INT_n            |
        i_opcode_x86_INT_3            |
        i_opcode_x86_INT_4            |
        i_opcode_x86_IRET           |
        i_opcode_x86_Jcc_short |
        i_opcode_x86_JCXZ           |
        i_opcode_x86_JMP_to_same_segment_short       |
        i_opcode_x86_JMP_to_same_segment_direct      |
        i_opcode_x86_JMP_to_same_segment_indirect    |
        i_opcode_x86_JMP_to_other_segment_direct     |
        i_opcode_x86_JMP_to_other_segment_indirect   |
        i_opcode_x86_LAHF          |
        i_opcode_x86_LDS          |
        i_opcode_x86_LEA |
        i_opcode_x86_LEAVE |
        i_opcode_x86_LES          |
        i_opcode_x86_LODS        |
        i_opcode_x86_LOOP                      |
        i_opcode_x86_LOOPZ          |
        i_opcode_x86_LOOPNZ     |
        i_opcode_x86_MOV_reg_to_reg_mem              |
        i_opcode_x86_MOV_reg_mem_to_reg              |
        i_opcode_x86_MOV_imm_to_reg_mem              |
        i_opcode_x86_MOV_imm_to_reg                  |
        i_opcode_x86_MOV_mem_to_acc                  |
        i_opcode_x86_MOV_acc_to_mem                  |
        i_opcode_x86_MOV_reg_mem_to_sreg             |
        i_opcode_x86_MOV_sreg_to_reg_mem             |
        i_opcode_x86_MOVS |
        i_opcode_x86_MUL_acc_with_reg_mem            |
        i_opcode_x86_NEG   |
        i_opcode_x86_NOP                |
        i_opcode_x86_NOT   |
        i_opcode_x86_OR_reg_to_reg_mem               |
        i_opcode_x86_OR_reg_mem_to_reg               |
        i_opcode_x86_OR_imm_to_reg_mem               |
        i_opcode_x86_OR_imm_to_acc                   |
        i_opcode_x86_OUT_port_fixed                  |
        i_opcode_x86_OUT_port_variable               |
        i_opcode_x86_OUTS              |
        i_opcode_x86_POP_reg_mem                     |
        i_opcode_x86_POP_reg                         |
        i_opcode_x86_POP_sreg_2                      |
        i_opcode_x86_POPA  |
        i_opcode_x86_POPF |
        i_opcode_x86_PUSH_reg_mem                    |
        i_opcode_x86_PUSH_reg                        |
        i_opcode_x86_PUSH_sreg_2                     |
        i_opcode_x86_PUSH_imm                        |
        i_opcode_x86_PUSHA      |
        i_opcode_x86_PUSHF     |
        i_opcode_x86_RCL_reg_mem_by_1                |
        i_opcode_x86_RCL_reg_mem_by_CL               |
        i_opcode_x86_RCL_reg_mem_by_imm              |
        i_opcode_x86_RCR_reg_mem_by_1                |
        i_opcode_x86_RCR_reg_mem_by_CL               |
        i_opcode_x86_RCR_reg_mem_by_imm              |
        i_opcode_x86_RET_near |
        i_opcode_x86_RET_near_imm |
        i_opcode_x86_RET_far |
        i_opcode_x86_RET_far_imm |
        i_opcode_x86_ROL_reg_mem_by_1                |
        i_opcode_x86_ROL_reg_mem_by_CL               |
        i_opcode_x86_ROL_reg_mem_by_imm              |
        i_opcode_x86_ROR_reg_mem_by_1                |
        i_opcode_x86_ROR_reg_mem_by_CL               |
        i_opcode_x86_ROR_reg_mem_by_imm              |
        i_opcode_x86_SAHF        |
        i_opcode_x86_SAR_reg_mem_by_1                |
        i_opcode_x86_SAR_reg_mem_by_CL               |
        i_opcode_x86_SAR_reg_mem_by_imm              |
        i_opcode_x86_SBB_reg_to_reg_mem              |
        i_opcode_x86_SBB_reg_mem_to_reg              |
        i_opcode_x86_SBB_imm_to_reg_mem              |
        i_opcode_x86_SBB_imm_to_acc                  |
        i_opcode_x86_SCAS                |
        i_opcode_x86_SHL_reg_mem_by_1                |
        i_opcode_x86_SHL_reg_mem_by_CL               |
        i_opcode_x86_SHL_reg_mem_by_imm              |
        i_opcode_x86_SHR_reg_mem_by_1                |
        i_opcode_x86_SHR_reg_mem_by_CL               |
        i_opcode_x86_SHR_reg_mem_by_imm              |
        i_opcode_x86_STC              |
        i_opcode_x86_STD          |
        i_opcode_x86_STI   |
        i_opcode_x86_STOS          |
        i_opcode_x86_SUB_reg_to_reg_mem              |
        i_opcode_x86_SUB_reg_mem_to_reg              |
        i_opcode_x86_SUB_imm_to_reg_mem              |
        i_opcode_x86_SUB_imm_to_acc                  |
        i_opcode_x86_PUSH_reg_mem_and_reg            |
        i_opcode_x86_TEST_reg_mem_and_reg            |
        i_opcode_x86_TEST_imm_and_reg_mem            |
        i_opcode_x86_TEST                |
        i_opcode_x86_WAIT                       |
        i_opcode_x86_XCHG_reg_mem_with_reg           |
        i_opcode_x86_XCHG_reg_with_acc_short         |
        i_opcode_x86_XLAT  |
        i_opcode_x86_XOR_reg_to_reg_mem              |
        i_opcode_x86_XOR_reg_mem_to_reg              |
        i_opcode_x86_XOR_imm_to_reg_mem              |
        i_opcode_x86_XOR_imm_to_acc                  |
        1'b0;

    assign o_opcode_byte_2 =
        i_opcode_x86_AAD |
        i_opcode_x86_AAM |
        i_opcode_x86_BSF |
        i_opcode_x86_BSR |
        i_opcode_x86_BSWAP |
        i_opcode_x86_BT_reg_mem_with_imm |
        i_opcode_x86_BT_reg_mem_with_reg |
        i_opcode_x86_BTC_reg_mem_with_imm |
        i_opcode_x86_BTC_reg_mem_with_reg |
        i_opcode_x86_BTR_reg_mem_with_imm |
        i_opcode_x86_BTR_reg_mem_with_reg |
        i_opcode_x86_BTS_reg_mem_with_imm |
        i_opcode_x86_BTS_reg_mem_with_reg |
        i_opcode_x86_CLTS |
        i_opcode_x86_CMPXCHG |
        i_opcode_x86_CPUID |
        i_opcode_x86_IMUL_reg_with_reg_mem |
        i_opcode_x86_INVD |
        i_opcode_x86_INVLPG |
        i_opcode_x86_Jcc_near |
        i_opcode_x86_LAR |
        i_opcode_x86_LFS |
        i_opcode_x86_LGDT |
        i_opcode_x86_LGS |
        i_opcode_x86_LIDT |
        i_opcode_x86_LLDT |
        i_opcode_x86_LMSW |
        i_opcode_x86_LSL |
        i_opcode_x86_LSS |
        i_opcode_x86_LTR |
        i_opcode_x86_MOV_CR_from_reg |
        i_opcode_x86_MOV_reg_from_CR |
        i_opcode_x86_MOV_DR_from_reg |
        i_opcode_x86_MOV_reg_from_DR |
        i_opcode_x86_MOV_TR_from_reg |
        i_opcode_x86_MOV_reg_from_TR |
        i_opcode_x86_MOVSX_reg_mem_to_reg |
        i_opcode_x86_MOVZX_reg_mem_to_reg |
        i_opcode_x86_NOP_multibyte |
        i_opcode_x86_POP_sreg_3 |
        i_opcode_x86_PUSH_sreg_3 |
        i_opcode_x86_RDMSR |
        i_opcode_x86_RDPMC |
        i_opcode_x86_RDTSC |
        i_opcode_x86_RSM |
        i_opcode_x86_SETcc |
        i_opcode_x86_SHLD_reg_mem_by_imm |
        i_opcode_x86_SHLD_reg_mem_by_CL |
        i_opcode_x86_SHRD_reg_mem_by_imm |
        i_opcode_x86_SHRD_reg_mem_by_CL |
        i_opcode_x86_SIDT |
        i_opcode_x86_SLDT |
        i_opcode_x86_SMSW |
        i_opcode_x86_STR |
        i_opcode_x86_UD0 |
        i_opcode_x86_UD1 |
        i_opcode_x86_UD2 |
        i_opcode_x86_VERR |
        i_opcode_x86_VERW |
        i_opcode_x86_WBINVD |
        i_opcode_x86_WRMSR |
        i_opcode_x86_SHRD_reg_mem_by_CL |
        i_opcode_x86_XADD |
        i_opcode_ext_2byte |
        1'b0;

    assign o_opcode_byte_3 =
        i_opcode_x86_INVPCID |
        i_opcode_x86_MOVBE_reg_mem_to_reg |
        i_opcode_x86_MOVBE_reg_to_reg_mem |
        i_opcode_x86_RDTSCP |
        1'b0;

endmodule
