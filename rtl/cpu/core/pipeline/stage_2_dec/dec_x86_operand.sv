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
//  File       : dec_x86_operand.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Operand decode aggregator that combines ModRM, SIB, displacement and
//  immediate fields into operand descriptors.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction_bytes, i_default_op_size,
//  i_opsz_override, i_adsz_override, i_opcode_x86_CMOVcc, i_opcode_ext_2byte,
//  i_opcode_ext_modrm, among others.
//
//  The output interface includes o_tttn, o_gpr_reg_index_valid,
//  o_gpr_reg_index, o_seg_reg_index_valid, o_seg_reg_index, o_w_valid, o_w,
//  among others.
//
//  Continuous assignments include o_tttn = field_tttn; o_gpr_reg_index_valid =
//  field_gpr_reg_index_valid; o_gpr_reg_index = field_gpr_reg_index;
//  o_seg_reg_index_valid = field_seg_reg_index_valid; o_seg_reg_index =
//  field_seg_reg_index.
//
//  Classify displacement sizes from ModRM/SIB and opcode form for the operand
//  field decoder.
//
//  The module instantiates dec_x86_operand_field (u_field),
//  dec_x86_operand_mod_rm (u_modrm), dec_x86_operand_sib (u_sib) and
//  dec_x86_operand_disp_imm (u_disp_imm).
//
//  Classify displacement sizes from ModRM/SIB and opcode form for the operand
//  field decoder.
//
//  Interface control equations include o_w_valid = field_w_valid; o_s_valid =
//  field_s_valid; o_base_reg_valid = sib_present_eff ? sib_base_reg_valid :
//  modrm_base_reg_valid; o_index_reg_valid = sib_present_eff ?
//  sib_index_reg_valid : modrm_index_reg_valid; o_gpr_reg_valid =
//  modrm_gpr_reg_valid.
// ============================================================================

`include "openx86_defs.h.sv"

module dec_x86_operand (
    // =========================
    // instruction inputs
    // =========================
    input  logic [15: 0][7: 0] i_instruction_bytes, // Number of bytes for instruction
    input  logic [2: 0]        i_default_op_size, // Default operation size
    input  logic               i_opsz_override, // Opsz override
    input  logic               i_adsz_override, // Adsz override
    input  logic               i_opcode_x86_CMOVcc,                          // conditional_move
    input  logic               i_opcode_ext_2byte, // Opcode external 2byte
    input  logic               i_opcode_ext_modrm, // Opcode external modrm
    input  logic               i_opcode_ext_imm8, // Opcode external imm8

    // =========================
    // opcode hit signals (passed through to field module)
    // =========================
    input  logic               i_opcode_x86_AAA,                             // ASCII_adjust_after_add
    input  logic               i_opcode_x86_AAD,                             // ASCII_AX_before_div
    input  logic               i_opcode_x86_AAM,                             // ASCII_AX_after_mul
    input  logic               i_opcode_x86_AAS,                             // ASCII_adjust_after_sub
    input  logic               i_opcode_x86_ADC_reg_to_reg_mem, // Opcode x86 adc register to register memory
    input  logic               i_opcode_x86_ADC_reg_mem_to_reg, // Opcode x86 adc register memory to register
    input  logic               i_opcode_x86_ADC_imm_to_reg_mem, // Opcode x86 adc immediate to register memory
    input  logic               i_opcode_x86_ADC_imm_to_acc, // Opcode x86 adc immediate to accumulator
    input  logic               i_opcode_x86_ADD_reg_to_reg_mem, // Opcode x86 add register to register memory
    input  logic               i_opcode_x86_ADD_reg_mem_to_reg, // Opcode x86 add register memory to register
    input  logic               i_opcode_x86_ADD_imm_to_reg_mem, // Opcode x86 add immediate to register memory
    input  logic               i_opcode_x86_ADD_imm_to_acc, // Opcode x86 add immediate to accumulator
    input  logic               i_opcode_x86_AND_reg_to_reg_mem, // Opcode x86 and register to register memory
    input  logic               i_opcode_x86_AND_reg_mem_to_reg, // Opcode x86 and register memory to register
    input  logic               i_opcode_x86_AND_imm_to_reg_mem, // Opcode x86 and immediate to register memory
    input  logic               i_opcode_x86_AND_imm_to_acc, // Opcode x86 and immediate to accumulator
    input  logic               i_opcode_x86_ARPL,                            // adjust_RPL_field_of_selector
    input  logic               i_opcode_x86_BOUND,                           // check_array_against_bounds
    input  logic               i_opcode_x86_BSF,                             // bit_scan_forward
    input  logic               i_opcode_x86_BSR,                             // bit_scan_reverse
    input  logic               i_opcode_x86_BSWAP,                           // byte_swap
    input  logic               i_opcode_x86_BT_reg_mem_with_imm, // Opcode x86 bt register memory with immediate
    input  logic               i_opcode_x86_BT_reg_mem_with_reg, // Opcode x86 bt register memory with register
    input  logic               i_opcode_x86_BTC_reg_mem_with_imm, // Opcode x86 btc register memory with immediate
    input  logic               i_opcode_x86_BTC_reg_mem_with_reg, // Opcode x86 btc register memory with register
    input  logic               i_opcode_x86_BTR_reg_mem_with_imm, // Opcode x86 btr register memory with immediate
    input  logic               i_opcode_x86_BTR_reg_mem_with_reg, // Opcode x86 btr register memory with register
    input  logic               i_opcode_x86_BTS_reg_mem_with_imm, // Opcode x86 bts register memory with immediate
    input  logic               i_opcode_x86_BTS_reg_mem_with_reg, // Opcode x86 bts register memory with register
    input  logic               i_opcode_x86_CALL_in_same_segment_direct, // Opcode x86 call in same segment direct
    input  logic               i_opcode_x86_CALL_in_same_segment_indirect, // Opcode x86 call in same segment indirect
    input  logic               i_opcode_x86_CALL_in_other_segment_direct, // Opcode x86 call in other segment direct
    input  logic               i_opcode_x86_CALL_in_other_segment_indirect, // Opcode x86 call in other segment indirect
    input  logic               i_opcode_x86_CBW,                             // convert_byte_to_word
    input  logic               i_opcode_x86_CDQ,                             // convert_double_word_to_quad_word
    input  logic               i_opcode_x86_CLC,                             // carry
    input  logic               i_opcode_x86_CLD,                             // dir
    input  logic               i_opcode_x86_CLI,                             // int_en
    input  logic               i_opcode_x86_CLTS,                            // clear_task_switched_flag
    input  logic               i_opcode_x86_CMC,                             // carry
    input  logic               i_opcode_x86_CMP_mem_with_reg, // Opcode x86 cmp memory with register
    input  logic               i_opcode_x86_CMP_reg_with_mem, // Opcode x86 cmp register with memory
    input  logic               i_opcode_x86_CMP_imm_with_reg_mem, // Opcode x86 cmp immediate with register memory
    input  logic               i_opcode_x86_CMP,                             // imm_with_acc
    input  logic               i_opcode_x86_CMPS,                            // compare_string_operands
    input  logic               i_opcode_x86_CMPXCHG,                         // compare_and_exchange
    input  logic               i_opcode_x86_CPUID,                           // CPU_identification
    input  logic               i_opcode_x86_CWD,                             // convert_word_to_double
    input  logic               i_opcode_x86_CWDE,                            // convert_word_to_double
    input  logic               i_opcode_x86_DAA,                             // decimal_adjust_AL_after_add
    input  logic               i_opcode_x86_DAS,                             // decimal_adjust_AL_after_sub
    input  logic               i_opcode_x86_DEC_reg_mem, // Opcode x86 decode register memory
    input  logic               i_opcode_x86_DEC_reg, // Opcode x86 decode register
    input  logic               i_opcode_x86_DIV_acc_by_reg_mem, // Opcode x86 division accumulator by register memory
    input  logic               i_opcode_x86_HLT,                             // halt
    input  logic               i_opcode_x86_IDIV_acc_by_reg_mem, // Opcode x86 idiv accumulator by register memory
    input  logic               i_opcode_x86_IMUL_acc_with_reg_mem, // Opcode x86 imul accumulator with register memory
    input  logic               i_opcode_x86_IMUL_reg_with_reg_mem, // Opcode x86 imul register with register memory
    input  logic               i_opcode_x86_IMUL_reg_mem_with_imm_to_reg, // Opcode x86 imul register memory with immediate to register
    input  logic               i_opcode_x86_IN_port_fixed, // Opcode x86 in port fixed
    input  logic               i_opcode_x86_IN_port_variable, // Opcode x86 in port variable
    input  logic               i_opcode_x86_INC_reg_mem, // Opcode x86 inc register memory
    input  logic               i_opcode_x86_INC_reg, // Opcode x86 inc register
    input  logic               i_opcode_x86_INS,                             // input_from_DX_port
    input  logic               i_opcode_x86_INT_n,                           // interrupt_type
    input  logic               i_opcode_x86_INT_3,                           // interrupt_type
    input  logic               i_opcode_x86_INT_4,                           // interrupt_type
    input  logic               i_opcode_x86_INVD,                            // invalidate_cache
    input  logic               i_opcode_x86_INVLPG,                          // invalidate_TLB_entry
    input  logic               i_opcode_x86_INVPCID,                         // invalidate_process_ctx_id_without_pfx_operand_size
    input  logic               i_opcode_x86_IRET,                            // interrupt_return
    input  logic               i_opcode_x86_Jcc_short,                       // jump_if_cond_is_met
    input  logic               i_opcode_x86_Jcc_near,                        // jump_if_cond_is_met
    input  logic               i_opcode_x86_JCXZ,                            // jump_on_CX_zero
    input  logic               i_opcode_x86_JMP_to_same_segment_short, // Opcode x86 jump to same segment short
    input  logic               i_opcode_x86_JMP_to_same_segment_direct, // Opcode x86 jump to same segment direct
    input  logic               i_opcode_x86_JMP_to_same_segment_indirect, // Opcode x86 jump to same segment indirect
    input  logic               i_opcode_x86_JMP_to_other_segment_direct, // Opcode x86 jump to other segment direct
    input  logic               i_opcode_x86_JMP_to_other_segment_indirect, // Opcode x86 jump to other segment indirect
    input  logic               i_opcode_x86_LAHF,                            // load_flags_to_ah
    input  logic               i_opcode_x86_LAR,                             // load_access_rights_byte
    input  logic               i_opcode_x86_LDS,                             // load_pointer_to_DS
    input  logic               i_opcode_x86_LEA,                             // load_effective_address_to_reg
    input  logic               i_opcode_x86_ENTER,                           // enter_procedure
    input  logic               i_opcode_x86_LEAVE,                           // high_level_procedure_exit
    input  logic               i_opcode_x86_LES,                             // load_pointer_to_ES
    input  logic               i_opcode_x86_LFS,                             // load_pointer_to_FS
    input  logic               i_opcode_x86_LGDT,                            // load_global_descriptor_table_reg
    input  logic               i_opcode_x86_LGS,                             // load_pointer_to_GS
    input  logic               i_opcode_x86_LIDT,                            // load_interrupt_descriptor_table_reg
    input  logic               i_opcode_x86_LLDT,                            // load_local_descriptor_table_reg
    input  logic               i_opcode_x86_LMSW,                            // load_status_word
    input  logic               i_opcode_x86_LODS,                            // load_string_operand
    input  logic               i_opcode_x86_LOOP,                            // count
    input  logic               i_opcode_x86_LOOPZ,                           // count_while_zero
    input  logic               i_opcode_x86_LOOPNZ,                          // count_while_not_zero
    input  logic               i_opcode_x86_LSL,                             // load_segment_limit
    input  logic               i_opcode_x86_LSS,                             // load_pointer_to_SS
    input  logic               i_opcode_x86_LTR,                             // load_task_register
    input  logic               i_opcode_x86_MOV_reg_to_reg_mem, // Opcode x86 mov register to register memory
    input  logic               i_opcode_x86_MOV_reg_mem_to_reg, // Opcode x86 mov register memory to register
    input  logic               i_opcode_x86_MOV_imm_to_reg_mem, // Opcode x86 mov immediate to register memory
    input  logic               i_opcode_x86_MOV_imm_to_reg, // Opcode x86 mov immediate to register
    input  logic               i_opcode_x86_MOV_mem_to_acc, // Opcode x86 mov memory to accumulator
    input  logic               i_opcode_x86_MOV_acc_to_mem, // Opcode x86 mov accumulator to memory
    input  logic               i_opcode_x86_MOV_CR_from_reg, // Opcode x86 mov control register from register
    input  logic               i_opcode_x86_MOV_reg_from_CR, // Opcode x86 mov register from control register
    input  logic               i_opcode_x86_MOV_DR_from_reg, // Opcode x86 mov debug register from register
    input  logic               i_opcode_x86_MOV_reg_from_DR, // Opcode x86 mov register from debug register
    input  logic               i_opcode_x86_MOV_TR_from_reg, // Opcode x86 mov tr from register
    input  logic               i_opcode_x86_MOV_reg_from_TR, // Opcode x86 mov register from tr
    input  logic               i_opcode_x86_MOV_reg_mem_to_sreg, // Opcode x86 mov register memory to segment register
    input  logic               i_opcode_x86_MOV_sreg_to_reg_mem, // Opcode x86 mov segment register to register memory
    input  logic               i_opcode_x86_MOVBE_reg_mem_to_reg,            // move_data_after_swapping_bytes
    input  logic               i_opcode_x86_MOVBE_reg_to_reg_mem,            // move_data_after_swapping_bytes
    input  logic               i_opcode_x86_MOVS,                            // move_data_from_string_to_string
    input  logic               i_opcode_x86_MOVSX_reg_mem_to_reg,            // move_with_sign_extend
    input  logic               i_opcode_x86_MOVZX_reg_mem_to_reg,            // move_with_zero_extend
    input  logic               i_opcode_x86_MUL_acc_with_reg_mem, // Opcode x86 multiplication accumulator with register memory
    input  logic               i_opcode_x86_NEG,                             // two_s_complement_negation
    input  logic               i_opcode_x86_NOP,                             // no_operation
    input  logic               i_opcode_x86_NOP_multibyte,                   // no_operation
    input  logic               i_opcode_x86_NOT,                             // one_s_complement_negation
    input  logic               i_opcode_x86_OR_reg_to_reg_mem, // Opcode x86 or register to register memory
    input  logic               i_opcode_x86_OR_reg_mem_to_reg, // Opcode x86 or register memory to register
    input  logic               i_opcode_x86_OR_imm_to_reg_mem, // Opcode x86 or immediate to register memory
    input  logic               i_opcode_x86_OR_imm_to_acc, // Opcode x86 or immediate to accumulator
    input  logic               i_opcode_x86_OUT_port_fixed, // Opcode x86 out port fixed
    input  logic               i_opcode_x86_OUT_port_variable, // Opcode x86 out port variable
    input  logic               i_opcode_x86_OUTS,                            // output_string
    input  logic               i_opcode_x86_POP_reg_mem, // Opcode x86 pop register memory
    input  logic               i_opcode_x86_POP_reg, // Opcode x86 pop register
    input  logic               i_opcode_x86_POP_sreg_2, // Opcode x86 pop segment register 2
    input  logic               i_opcode_x86_POP_sreg_3, // Opcode x86 pop segment register 3
    input  logic               i_opcode_x86_POPA,                            // popa_gpr
    input  logic               i_opcode_x86_POPF,                            // popf_flags
    input  logic               i_opcode_x86_PUSH_reg_mem, // Opcode x86 push register memory
    input  logic               i_opcode_x86_PUSH_reg, // Opcode x86 push register
    input  logic               i_opcode_x86_PUSH_sreg_2, // Opcode x86 push segment register 2
    input  logic               i_opcode_x86_PUSH_sreg_3, // Opcode x86 push segment register 3
    input  logic               i_opcode_x86_PUSH_imm, // Opcode x86 push immediate
    input  logic               i_opcode_x86_PUSHA,                           // pusha_gpr
    input  logic               i_opcode_x86_PUSHF,                           // pushf_flags
    input  logic               i_opcode_x86_RCL_reg_mem_by_1, // Opcode x86 rcl register memory by 1
    input  logic               i_opcode_x86_RCL_reg_mem_by_CL, // Opcode x86 rcl register memory by count low
    input  logic               i_opcode_x86_RCL_reg_mem_by_imm, // Opcode x86 rcl register memory by immediate
    input  logic               i_opcode_x86_RCR_reg_mem_by_1, // Opcode x86 rcr register memory by 1
    input  logic               i_opcode_x86_RCR_reg_mem_by_CL, // Opcode x86 rcr register memory by count low
    input  logic               i_opcode_x86_RCR_reg_mem_by_imm, // Opcode x86 rcr register memory by immediate
    input  logic               i_opcode_x86_RDMSR,                           // read_from_model_specific_reg
    input  logic               i_opcode_x86_RDPMC,                           // read_performance_monitoring_counters
    input  logic               i_opcode_x86_RDTSC,                           // read_time_stamp_counter
    input  logic               i_opcode_x86_RDTSCP,                          // read_time_stamp_counter_and_processor_id
    input  logic               i_opcode_x86_RET_near,                        // ret
    input  logic               i_opcode_x86_RET_near_imm,                    // ret
    input  logic               i_opcode_x86_RET_far,                         // ret
    input  logic               i_opcode_x86_RET_far_imm,                     // ret
    input  logic               i_opcode_x86_ROL_reg_mem_by_1, // Opcode x86 rol register memory by 1
    input  logic               i_opcode_x86_ROL_reg_mem_by_CL, // Opcode x86 rol register memory by count low
    input  logic               i_opcode_x86_ROL_reg_mem_by_imm, // Opcode x86 rol register memory by immediate
    input  logic               i_opcode_x86_ROR_reg_mem_by_1, // Opcode x86 ror register memory by 1
    input  logic               i_opcode_x86_ROR_reg_mem_by_CL, // Opcode x86 ror register memory by count low
    input  logic               i_opcode_x86_ROR_reg_mem_by_imm, // Opcode x86 ror register memory by immediate
    input  logic               i_opcode_x86_RSM,                             // resume_from_system_management_mode
    input  logic               i_opcode_x86_SAHF,                            // store_ah_to_flags
    input  logic               i_opcode_x86_SAR_reg_mem_by_1, // Opcode x86 sar register memory by 1
    input  logic               i_opcode_x86_SAR_reg_mem_by_CL, // Opcode x86 sar register memory by count low
    input  logic               i_opcode_x86_SAR_reg_mem_by_imm, // Opcode x86 sar register memory by immediate
    input  logic               i_opcode_x86_SBB_reg_to_reg_mem, // Opcode x86 sbb register to register memory
    input  logic               i_opcode_x86_SBB_reg_mem_to_reg, // Opcode x86 sbb register memory to register
    input  logic               i_opcode_x86_SBB_imm_to_reg_mem, // Opcode x86 sbb immediate to register memory
    input  logic               i_opcode_x86_SBB_imm_to_acc, // Opcode x86 sbb immediate to accumulator
    input  logic               i_opcode_x86_SCAS,                            // scan_string
    input  logic               i_opcode_x86_SETcc,                           // byte_set_on_condition
    input  logic               i_opcode_x86_SHL_reg_mem_by_1, // Opcode x86 shl register memory by 1
    input  logic               i_opcode_x86_SHL_reg_mem_by_CL, // Opcode x86 shl register memory by count low
    input  logic               i_opcode_x86_SHL_reg_mem_by_imm, // Opcode x86 shl register memory by immediate
    input  logic               i_opcode_x86_SHLD_reg_mem_by_imm, // Opcode x86 shld register memory by immediate
    input  logic               i_opcode_x86_SHLD_reg_mem_by_CL, // Opcode x86 shld register memory by count low
    input  logic               i_opcode_x86_SHR_reg_mem_by_1, // Opcode x86 shr register memory by 1
    input  logic               i_opcode_x86_SHR_reg_mem_by_CL, // Opcode x86 shr register memory by count low
    input  logic               i_opcode_x86_SHR_reg_mem_by_imm, // Opcode x86 shr register memory by immediate
    input  logic               i_opcode_x86_SHRD_reg_mem_by_imm, // Opcode x86 shrd register memory by immediate
    input  logic               i_opcode_x86_SHRD_reg_mem_by_CL, // Opcode x86 shrd register memory by count low
    input  logic               i_opcode_x86_SIDT,                            // store_interrupt_descriptor_table_register
    input  logic               i_opcode_x86_SLDT,                            // store_local_descriptor_table_register
    input  logic               i_opcode_x86_SMSW,                            // store_machine_status_word
    input  logic               i_opcode_x86_STC,                             // set_carry_flag
    input  logic               i_opcode_x86_STD,                             // set_direction_flag
    input  logic               i_opcode_x86_STI,                             // set_interrupt_enable_flag
    input  logic               i_opcode_x86_STOS,                            // store_string_data
    input  logic               i_opcode_x86_STR,                             // store_task_register
    input  logic               i_opcode_x86_SUB_reg_to_reg_mem, // Opcode x86 subtraction register to register memory
    input  logic               i_opcode_x86_SUB_reg_mem_to_reg, // Opcode x86 subtraction register memory to register
    input  logic               i_opcode_x86_SUB_imm_to_reg_mem, // Opcode x86 subtraction immediate to register memory
    input  logic               i_opcode_x86_SUB_imm_to_acc, // Opcode x86 subtraction immediate to accumulator
    input  logic               i_opcode_x86_PUSH_reg_mem_and_reg, // Opcode x86 push register memory and register
    input  logic               i_opcode_x86_TEST_reg_mem_and_reg, // Opcode x86 test register memory and register
    input  logic               i_opcode_x86_TEST_imm_and_reg_mem, // Opcode x86 test immediate and register memory
    input  logic               i_opcode_x86_TEST,                            // imm_and_acc
    input  logic               i_opcode_x86_UD0,                             // undefined_instruction
    input  logic               i_opcode_x86_UD1,                             // undefined_instruction
    input  logic               i_opcode_x86_UD2,                             // undefined_instruction
    input  logic               i_opcode_x86_VERR,                            // verify_a_segment_for_reading
    input  logic               i_opcode_x86_VERW,                            // verify_a_segment_for_writing
    input  logic               i_opcode_x86_WAIT,                            // wait
    input  logic               i_opcode_x86_WBINVD,                          // writeback_and_invalidate_data_cache
    input  logic               i_opcode_x86_WRMSR,                           // write_to_model_specific_register
    input  logic               i_opcode_x86_XADD,                            // exchange_and_add
    input  logic               i_opcode_x86_XCHG_reg_mem_with_reg, // Opcode x86 xchg register memory with register
    input  logic               i_opcode_x86_XCHG_reg_with_acc_short, // Opcode x86 xchg register with accumulator short
    input  logic               i_opcode_x86_XLAT,                            // table_look_up_translation
    input  logic               i_opcode_x86_XOR_reg_to_reg_mem, // Opcode x86 xor register to register memory
    input  logic               i_opcode_x86_XOR_reg_mem_to_reg, // Opcode x86 xor register memory to register
    input  logic               i_opcode_x86_XOR_imm_to_reg_mem, // Opcode x86 xor immediate to register memory
    input  logic               i_opcode_x86_XOR_imm_to_acc, // Opcode x86 xor immediate to accumulator

    // Decoded operand outputs
    output logic [3: 0]        o_tttn, // Tttn
    output logic               o_gpr_reg_index_valid, // Indicates a valid general-purpose register register index transfer
    output logic [2: 0]        o_gpr_reg_index, // General-purpose register register index
    output logic               o_seg_reg_index_valid, // Indicates a valid segment register index transfer
    output logic [2: 0]        o_seg_reg_index, // Segment register index
    output logic               o_w_valid, // Indicates a valid write transfer
    output logic               o_w, // Write
    output logic               o_s_valid, // Indicates a valid s transfer
    output logic               o_s, // S
    output logic [2: 0]        o_eee, // Eee
    output logic               o_modrm_present, // Modrm present
    output logic [1: 0]        o_mod, // Mod
    output logic [2: 0]        o_rm, // Rm
    output logic               o_imm_size_full, // Immediate size full
    output logic               o_imm_size_16b, // Immediate size 16b
    output logic               o_imm_size_8b, // Immediate size 8b
    output logic               o_imm_present, // Immediate present
    output logic               o_disp_size_full, // Displacement size full
    output logic               o_disp_size_8b, // Displacement size 8b
    output logic               o_disp_present, // Displacement present
    output logic               o_opcode_byte_1, // Opcode byte 1
    output logic               o_opcode_byte_2, // Opcode byte 2
    output logic               o_opcode_byte_3, // Opcode byte 3

    // Addressing mode outputs
    output logic [2: 0]        o_seg_reg_index_addr, // Segment register index address
    output logic               o_base_reg_valid, // Indicates a valid base register transfer
    output logic [2: 0]        o_base_reg_index, // Base register index
    output logic               o_index_reg_valid, // Indicates a valid index register transfer
    output logic [2: 0]        o_index_reg_index, // Index register index
    output logic               o_gpr_reg_valid, // Indicates a valid general-purpose register register transfer
    output logic [2: 0]        o_gpr_reg_index_addr, // General-purpose register register index address
    output logic [2: 0]        o_gpr_reg_bit_width, // General-purpose register register bit width
    output logic               o_disp_present_addr, // Displacement present address
    output logic               o_disp_size_8b_addr, // Displacement size 8b address
    output logic               o_disp_size_16b, // Displacement size 16b
    output logic               o_disp_size_32b, // Displacement size 32b
    output logic               o_sib_present, // Sib present
    output logic [1: 0]        o_scale, // Scale
    output logic               o_index_reg_valid_sib, // Index register valid sib
    output logic [2: 0]        o_index_reg_index_sib, // Index register index sib
    output logic               o_base_reg_valid_sib, // Base register valid sib
    output logic [2: 0]        o_base_reg_index_sib, // Base register index sib
    output logic               o_disp_size_1b_sib, // Displacement size 1b sib
    output logic               o_disp_size_4b_sib, // Displacement size 4b sib
    output logic               o_ea_undefined, // Ea undefined

    // Displacement and immediate values
    output logic [31: 0]       o_disp_value, // Displacement value
    output logic [31: 0]       o_imm_value, // Immediate value
    output logic [3: 0]        o_consume_byte_count, // Consume byte count
    output logic               o_decode_error // Decode error
);

    // Internal signals from field module
    logic [ 3: 0] field_tttn;
    logic         field_gpr_reg_index_valid;
    logic [ 2: 0] field_gpr_reg_index;
    logic         field_seg_reg_index_valid;
    logic [ 2: 0] field_seg_reg_index;
    logic         field_w_valid;
    logic         field_w;
    logic         field_s_valid;
    logic         field_s;
    logic [ 2: 0] field_eee;
    logic         field_modrm_present;
    logic [ 1: 0] field_mod;
    logic [ 2: 0] field_rm;
    logic         field_imm_size_full;
    logic         field_imm_size_16b;
    logic         field_imm_size_8b;
    logic         field_imm_present;
    logic         field_disp_size_full;
    logic         field_disp_size_8b;
    logic         field_disp_present;
    logic         field_opcode_byte_1;
    logic         field_opcode_byte_2;
    logic         field_opcode_byte_3;
    logic         field_decode_error;

    // Internal signals from modrm module
    logic [ 2: 0] modrm_seg_reg_index;
    logic         modrm_base_reg_valid;
    logic [ 2: 0] modrm_base_reg_index;
    logic         modrm_index_reg_valid;
    logic [ 2: 0] modrm_index_reg_index;
    logic         modrm_gpr_reg_valid;
    logic [ 2: 0] modrm_gpr_reg_index;
    logic [ 2: 0] modrm_gpr_reg_bit_width;
    logic         modrm_disp_present;
    logic         modrm_disp_size_8b;
    logic         modrm_disp_size_16b;
    logic         modrm_disp_size_32b;
    logic         modrm_sib_present;

    // Internal signals from sib module
    logic [ 1: 0] sib_scale;
    logic [ 2: 0] sib_seg_reg_index;
    logic         sib_index_reg_valid;
    logic [ 2: 0] sib_index_reg_index;
    logic         sib_base_reg_valid;
    logic [ 2: 0] sib_base_reg_index;
    logic         sib_disp_size_1b;
    logic         sib_disp_size_4b;
    logic         sib_ea_undefined;

    // Internal signals from disp_imm module
    logic [31: 0] disp_imm_disp_value;
    logic [31: 0] disp_imm_imm_value;
    logic [ 3: 0] disp_imm_consume_byte_count;
    logic         disp_imm_decode_error;

    // Field module instantiation
    dec_x86_operand_field u_field (
        .i_instruction                               (i_instruction_bytes[ 3: 0]),
        .i_opcode_x86_CMOVcc                         (i_opcode_x86_CMOVcc),
        .i_opcode_ext_2byte                          (i_opcode_ext_2byte),
        .i_opcode_ext_modrm                          (i_opcode_ext_modrm),
        .i_opcode_ext_imm8                           (i_opcode_ext_imm8),
        .i_opcode_x86_AAA                            (i_opcode_x86_AAA),
        .i_opcode_x86_AAD                            (i_opcode_x86_AAD),
        .i_opcode_x86_AAM                            (i_opcode_x86_AAM),
        .i_opcode_x86_AAS                            (i_opcode_x86_AAS),
        .i_opcode_x86_ADC_reg_to_reg_mem             (i_opcode_x86_ADC_reg_to_reg_mem),
        .i_opcode_x86_ADC_reg_mem_to_reg             (i_opcode_x86_ADC_reg_mem_to_reg),
        .i_opcode_x86_ADC_imm_to_reg_mem             (i_opcode_x86_ADC_imm_to_reg_mem),
        .i_opcode_x86_ADC_imm_to_acc                 (i_opcode_x86_ADC_imm_to_acc),
        .i_opcode_x86_ADD_reg_to_reg_mem             (i_opcode_x86_ADD_reg_to_reg_mem),
        .i_opcode_x86_ADD_reg_mem_to_reg             (i_opcode_x86_ADD_reg_mem_to_reg),
        .i_opcode_x86_ADD_imm_to_reg_mem             (i_opcode_x86_ADD_imm_to_reg_mem),
        .i_opcode_x86_ADD_imm_to_acc                 (i_opcode_x86_ADD_imm_to_acc),
        .i_opcode_x86_AND_reg_to_reg_mem             (i_opcode_x86_AND_reg_to_reg_mem),
        .i_opcode_x86_AND_reg_mem_to_reg             (i_opcode_x86_AND_reg_mem_to_reg),
        .i_opcode_x86_AND_imm_to_reg_mem             (i_opcode_x86_AND_imm_to_reg_mem),
        .i_opcode_x86_AND_imm_to_acc                 (i_opcode_x86_AND_imm_to_acc),
        .i_opcode_x86_ARPL                           (i_opcode_x86_ARPL),
        .i_opcode_x86_BOUND                          (i_opcode_x86_BOUND),
        .i_opcode_x86_BSF                            (i_opcode_x86_BSF),
        .i_opcode_x86_BSR                            (i_opcode_x86_BSR),
        .i_opcode_x86_BSWAP                          (i_opcode_x86_BSWAP),
        .i_opcode_x86_BT_reg_mem_with_imm            (i_opcode_x86_BT_reg_mem_with_imm),
        .i_opcode_x86_BT_reg_mem_with_reg            (i_opcode_x86_BT_reg_mem_with_reg),
        .i_opcode_x86_BTC_reg_mem_with_imm           (i_opcode_x86_BTC_reg_mem_with_imm),
        .i_opcode_x86_BTC_reg_mem_with_reg           (i_opcode_x86_BTC_reg_mem_with_reg),
        .i_opcode_x86_BTR_reg_mem_with_imm           (i_opcode_x86_BTR_reg_mem_with_imm),
        .i_opcode_x86_BTR_reg_mem_with_reg           (i_opcode_x86_BTR_reg_mem_with_reg),
        .i_opcode_x86_BTS_reg_mem_with_imm           (i_opcode_x86_BTS_reg_mem_with_imm),
        .i_opcode_x86_BTS_reg_mem_with_reg           (i_opcode_x86_BTS_reg_mem_with_reg),
        .i_opcode_x86_CALL_in_same_segment_direct    (i_opcode_x86_CALL_in_same_segment_direct),
        .i_opcode_x86_CALL_in_same_segment_indirect  (i_opcode_x86_CALL_in_same_segment_indirect),
        .i_opcode_x86_CALL_in_other_segment_direct   (i_opcode_x86_CALL_in_other_segment_direct),
        .i_opcode_x86_CALL_in_other_segment_indirect (i_opcode_x86_CALL_in_other_segment_indirect),
        .i_opcode_x86_CBW                            (i_opcode_x86_CBW),
        .i_opcode_x86_CDQ                            (i_opcode_x86_CDQ),
        .i_opcode_x86_CLC                            (i_opcode_x86_CLC),
        .i_opcode_x86_CLD                            (i_opcode_x86_CLD),
        .i_opcode_x86_CLI                            (i_opcode_x86_CLI),
        .i_opcode_x86_CLTS                           (i_opcode_x86_CLTS),
        .i_opcode_x86_CMC                            (i_opcode_x86_CMC),
        .i_opcode_x86_CMP_mem_with_reg               (i_opcode_x86_CMP_mem_with_reg),
        .i_opcode_x86_CMP_reg_with_mem               (i_opcode_x86_CMP_reg_with_mem),
        .i_opcode_x86_CMP_imm_with_reg_mem           (i_opcode_x86_CMP_imm_with_reg_mem),
        .i_opcode_x86_CMP                            (i_opcode_x86_CMP),
        .i_opcode_x86_CMPS                           (i_opcode_x86_CMPS),
        .i_opcode_x86_CMPXCHG                        (i_opcode_x86_CMPXCHG),
        .i_opcode_x86_CPUID                          (i_opcode_x86_CPUID),
        .i_opcode_x86_CWD                            (i_opcode_x86_CWD),
        .i_opcode_x86_CWDE                           (i_opcode_x86_CWDE),
        .i_opcode_x86_DAA                            (i_opcode_x86_DAA),
        .i_opcode_x86_DAS                            (i_opcode_x86_DAS),
        .i_opcode_x86_DEC_reg_mem                    (i_opcode_x86_DEC_reg_mem),
        .i_opcode_x86_DEC_reg                        (i_opcode_x86_DEC_reg),
        .i_opcode_x86_DIV_acc_by_reg_mem             (i_opcode_x86_DIV_acc_by_reg_mem),
        .i_opcode_x86_HLT                            (i_opcode_x86_HLT),
        .i_opcode_x86_IDIV_acc_by_reg_mem            (i_opcode_x86_IDIV_acc_by_reg_mem),
        .i_opcode_x86_IMUL_acc_with_reg_mem          (i_opcode_x86_IMUL_acc_with_reg_mem),
        .i_opcode_x86_IMUL_reg_with_reg_mem          (i_opcode_x86_IMUL_reg_with_reg_mem),
        .i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   (i_opcode_x86_IMUL_reg_mem_with_imm_to_reg),
        .i_opcode_x86_IN_port_fixed                  (i_opcode_x86_IN_port_fixed),
        .i_opcode_x86_IN_port_variable               (i_opcode_x86_IN_port_variable),
        .i_opcode_x86_INC_reg_mem                    (i_opcode_x86_INC_reg_mem),
        .i_opcode_x86_INC_reg                        (i_opcode_x86_INC_reg),
        .i_opcode_x86_INS                            (i_opcode_x86_INS),
        .i_opcode_x86_INT_n                          (i_opcode_x86_INT_n),
        .i_opcode_x86_INT_3                          (i_opcode_x86_INT_3),
        .i_opcode_x86_INT_4                          (i_opcode_x86_INT_4),
        .i_opcode_x86_INVD                           (i_opcode_x86_INVD),
        .i_opcode_x86_INVLPG                         (i_opcode_x86_INVLPG),
        .i_opcode_x86_INVPCID                        (i_opcode_x86_INVPCID),
        .i_opcode_x86_IRET                           (i_opcode_x86_IRET),
        .i_opcode_x86_Jcc_short                      (i_opcode_x86_Jcc_short),
        .i_opcode_x86_Jcc_near                       (i_opcode_x86_Jcc_near),
        .i_opcode_x86_JCXZ                           (i_opcode_x86_JCXZ),
        .i_opcode_x86_JMP_to_same_segment_short      (i_opcode_x86_JMP_to_same_segment_short),
        .i_opcode_x86_JMP_to_same_segment_direct     (i_opcode_x86_JMP_to_same_segment_direct),
        .i_opcode_x86_JMP_to_same_segment_indirect   (i_opcode_x86_JMP_to_same_segment_indirect),
        .i_opcode_x86_JMP_to_other_segment_direct    (i_opcode_x86_JMP_to_other_segment_direct),
        .i_opcode_x86_JMP_to_other_segment_indirect  (i_opcode_x86_JMP_to_other_segment_indirect),
        .i_opcode_x86_LAHF                           (i_opcode_x86_LAHF),
        .i_opcode_x86_LAR                            (i_opcode_x86_LAR),
        .i_opcode_x86_LDS                            (i_opcode_x86_LDS),
        .i_opcode_x86_LEA                            (i_opcode_x86_LEA),
        .i_opcode_x86_ENTER                          (i_opcode_x86_ENTER),
        .i_opcode_x86_LEAVE                          (i_opcode_x86_LEAVE),
        .i_opcode_x86_LES                            (i_opcode_x86_LES),
        .i_opcode_x86_LFS                            (i_opcode_x86_LFS),
        .i_opcode_x86_LGDT                           (i_opcode_x86_LGDT),
        .i_opcode_x86_LGS                            (i_opcode_x86_LGS),
        .i_opcode_x86_LIDT                           (i_opcode_x86_LIDT),
        .i_opcode_x86_LLDT                           (i_opcode_x86_LLDT),
        .i_opcode_x86_LMSW                           (i_opcode_x86_LMSW),
        .i_opcode_x86_LODS                           (i_opcode_x86_LODS),
        .i_opcode_x86_LOOP                           (i_opcode_x86_LOOP),
        .i_opcode_x86_LOOPZ                          (i_opcode_x86_LOOPZ),
        .i_opcode_x86_LOOPNZ                         (i_opcode_x86_LOOPNZ),
        .i_opcode_x86_LSL                            (i_opcode_x86_LSL),
        .i_opcode_x86_LSS                            (i_opcode_x86_LSS),
        .i_opcode_x86_LTR                            (i_opcode_x86_LTR),
        .i_opcode_x86_MOV_reg_to_reg_mem             (i_opcode_x86_MOV_reg_to_reg_mem),
        .i_opcode_x86_MOV_reg_mem_to_reg             (i_opcode_x86_MOV_reg_mem_to_reg),
        .i_opcode_x86_MOV_imm_to_reg_mem             (i_opcode_x86_MOV_imm_to_reg_mem),
        .i_opcode_x86_MOV_imm_to_reg                 (i_opcode_x86_MOV_imm_to_reg),
        .i_opcode_x86_MOV_mem_to_acc                 (i_opcode_x86_MOV_mem_to_acc),
        .i_opcode_x86_MOV_acc_to_mem                 (i_opcode_x86_MOV_acc_to_mem),
        .i_opcode_x86_MOV_CR_from_reg                (i_opcode_x86_MOV_CR_from_reg),
        .i_opcode_x86_MOV_reg_from_CR                (i_opcode_x86_MOV_reg_from_CR),
        .i_opcode_x86_MOV_DR_from_reg                (i_opcode_x86_MOV_DR_from_reg),
        .i_opcode_x86_MOV_reg_from_DR                (i_opcode_x86_MOV_reg_from_DR),
        .i_opcode_x86_MOV_TR_from_reg                (i_opcode_x86_MOV_TR_from_reg),
        .i_opcode_x86_MOV_reg_from_TR                (i_opcode_x86_MOV_reg_from_TR),
        .i_opcode_x86_MOV_reg_mem_to_sreg            (i_opcode_x86_MOV_reg_mem_to_sreg),
        .i_opcode_x86_MOV_sreg_to_reg_mem            (i_opcode_x86_MOV_sreg_to_reg_mem),
        .i_opcode_x86_MOVBE_reg_mem_to_reg           (i_opcode_x86_MOVBE_reg_mem_to_reg),
        .i_opcode_x86_MOVBE_reg_to_reg_mem           (i_opcode_x86_MOVBE_reg_to_reg_mem),
        .i_opcode_x86_MOVS                           (i_opcode_x86_MOVS),
        .i_opcode_x86_MOVSX_reg_mem_to_reg           (i_opcode_x86_MOVSX_reg_mem_to_reg),
        .i_opcode_x86_MOVZX_reg_mem_to_reg           (i_opcode_x86_MOVZX_reg_mem_to_reg),
        .i_opcode_x86_MUL_acc_with_reg_mem           (i_opcode_x86_MUL_acc_with_reg_mem),
        .i_opcode_x86_NEG                            (i_opcode_x86_NEG),
        .i_opcode_x86_NOP                            (i_opcode_x86_NOP),
        .i_opcode_x86_NOP_multibyte                  (i_opcode_x86_NOP_multibyte),
        .i_opcode_x86_NOT                            (i_opcode_x86_NOT),
        .i_opcode_x86_OR_reg_to_reg_mem              (i_opcode_x86_OR_reg_to_reg_mem),
        .i_opcode_x86_OR_reg_mem_to_reg              (i_opcode_x86_OR_reg_mem_to_reg),
        .i_opcode_x86_OR_imm_to_reg_mem              (i_opcode_x86_OR_imm_to_reg_mem),
        .i_opcode_x86_OR_imm_to_acc                  (i_opcode_x86_OR_imm_to_acc),
        .i_opcode_x86_OUT_port_fixed                 (i_opcode_x86_OUT_port_fixed),
        .i_opcode_x86_OUT_port_variable              (i_opcode_x86_OUT_port_variable),
        .i_opcode_x86_OUTS                           (i_opcode_x86_OUTS),
        .i_opcode_x86_POP_reg_mem                    (i_opcode_x86_POP_reg_mem),
        .i_opcode_x86_POP_reg                        (i_opcode_x86_POP_reg),
        .i_opcode_x86_POP_sreg_2                     (i_opcode_x86_POP_sreg_2),
        .i_opcode_x86_POP_sreg_3                     (i_opcode_x86_POP_sreg_3),
        .i_opcode_x86_POPA                           (i_opcode_x86_POPA),
        .i_opcode_x86_POPF                           (i_opcode_x86_POPF),
        .i_opcode_x86_PUSH_reg_mem                   (i_opcode_x86_PUSH_reg_mem),
        .i_opcode_x86_PUSH_reg                       (i_opcode_x86_PUSH_reg),
        .i_opcode_x86_PUSH_sreg_2                    (i_opcode_x86_PUSH_sreg_2),
        .i_opcode_x86_PUSH_sreg_3                    (i_opcode_x86_PUSH_sreg_3),
        .i_opcode_x86_PUSH_imm                       (i_opcode_x86_PUSH_imm),
        .i_opcode_x86_PUSHA                          (i_opcode_x86_PUSHA),
        .i_opcode_x86_PUSHF                          (i_opcode_x86_PUSHF),
        .i_opcode_x86_RCL_reg_mem_by_1               (i_opcode_x86_RCL_reg_mem_by_1),
        .i_opcode_x86_RCL_reg_mem_by_CL              (i_opcode_x86_RCL_reg_mem_by_CL),
        .i_opcode_x86_RCL_reg_mem_by_imm             (i_opcode_x86_RCL_reg_mem_by_imm),
        .i_opcode_x86_RCR_reg_mem_by_1               (i_opcode_x86_RCR_reg_mem_by_1),
        .i_opcode_x86_RCR_reg_mem_by_CL              (i_opcode_x86_RCR_reg_mem_by_CL),
        .i_opcode_x86_RCR_reg_mem_by_imm             (i_opcode_x86_RCR_reg_mem_by_imm),
        .i_opcode_x86_RDMSR                          (i_opcode_x86_RDMSR),
        .i_opcode_x86_RDPMC                          (i_opcode_x86_RDPMC),
        .i_opcode_x86_RDTSC                          (i_opcode_x86_RDTSC),
        .i_opcode_x86_RDTSCP                         (i_opcode_x86_RDTSCP),
        .i_opcode_x86_RET_near                       (i_opcode_x86_RET_near),
        .i_opcode_x86_RET_near_imm                   (i_opcode_x86_RET_near_imm),
        .i_opcode_x86_RET_far                        (i_opcode_x86_RET_far),
        .i_opcode_x86_RET_far_imm                    (i_opcode_x86_RET_far_imm),
        .i_opcode_x86_ROL_reg_mem_by_1               (i_opcode_x86_ROL_reg_mem_by_1),
        .i_opcode_x86_ROL_reg_mem_by_CL              (i_opcode_x86_ROL_reg_mem_by_CL),
        .i_opcode_x86_ROL_reg_mem_by_imm             (i_opcode_x86_ROL_reg_mem_by_imm),
        .i_opcode_x86_ROR_reg_mem_by_1               (i_opcode_x86_ROR_reg_mem_by_1),
        .i_opcode_x86_ROR_reg_mem_by_CL              (i_opcode_x86_ROR_reg_mem_by_CL),
        .i_opcode_x86_ROR_reg_mem_by_imm             (i_opcode_x86_ROR_reg_mem_by_imm),
        .i_opcode_x86_RSM                            (i_opcode_x86_RSM),
        .i_opcode_x86_SAHF                           (i_opcode_x86_SAHF),
        .i_opcode_x86_SAR_reg_mem_by_1               (i_opcode_x86_SAR_reg_mem_by_1),
        .i_opcode_x86_SAR_reg_mem_by_CL              (i_opcode_x86_SAR_reg_mem_by_CL),
        .i_opcode_x86_SAR_reg_mem_by_imm             (i_opcode_x86_SAR_reg_mem_by_imm),
        .i_opcode_x86_SBB_reg_to_reg_mem             (i_opcode_x86_SBB_reg_to_reg_mem),
        .i_opcode_x86_SBB_reg_mem_to_reg             (i_opcode_x86_SBB_reg_mem_to_reg),
        .i_opcode_x86_SBB_imm_to_reg_mem             (i_opcode_x86_SBB_imm_to_reg_mem),
        .i_opcode_x86_SBB_imm_to_acc                 (i_opcode_x86_SBB_imm_to_acc),
        .i_opcode_x86_SCAS                           (i_opcode_x86_SCAS),
        .i_opcode_x86_SETcc                          (i_opcode_x86_SETcc),
        .i_opcode_x86_SHL_reg_mem_by_1               (i_opcode_x86_SHL_reg_mem_by_1),
        .i_opcode_x86_SHL_reg_mem_by_CL              (i_opcode_x86_SHL_reg_mem_by_CL),
        .i_opcode_x86_SHL_reg_mem_by_imm             (i_opcode_x86_SHL_reg_mem_by_imm),
        .i_opcode_x86_SHLD_reg_mem_by_imm            (i_opcode_x86_SHLD_reg_mem_by_imm),
        .i_opcode_x86_SHLD_reg_mem_by_CL             (i_opcode_x86_SHLD_reg_mem_by_CL),
        .i_opcode_x86_SHR_reg_mem_by_1               (i_opcode_x86_SHR_reg_mem_by_1),
        .i_opcode_x86_SHR_reg_mem_by_CL              (i_opcode_x86_SHR_reg_mem_by_CL),
        .i_opcode_x86_SHR_reg_mem_by_imm             (i_opcode_x86_SHR_reg_mem_by_imm),
        .i_opcode_x86_SHRD_reg_mem_by_imm            (i_opcode_x86_SHRD_reg_mem_by_imm),
        .i_opcode_x86_SHRD_reg_mem_by_CL             (i_opcode_x86_SHRD_reg_mem_by_CL),
        .i_opcode_x86_SIDT                           (i_opcode_x86_SIDT),
        .i_opcode_x86_SLDT                           (i_opcode_x86_SLDT),
        .i_opcode_x86_SMSW                           (i_opcode_x86_SMSW),
        .i_opcode_x86_STC                            (i_opcode_x86_STC),
        .i_opcode_x86_STD                            (i_opcode_x86_STD),
        .i_opcode_x86_STI                            (i_opcode_x86_STI),
        .i_opcode_x86_STOS                           (i_opcode_x86_STOS),
        .i_opcode_x86_STR                            (i_opcode_x86_STR),
        .i_opcode_x86_SUB_reg_to_reg_mem             (i_opcode_x86_SUB_reg_to_reg_mem),
        .i_opcode_x86_SUB_reg_mem_to_reg             (i_opcode_x86_SUB_reg_mem_to_reg),
        .i_opcode_x86_SUB_imm_to_reg_mem             (i_opcode_x86_SUB_imm_to_reg_mem),
        .i_opcode_x86_SUB_imm_to_acc                 (i_opcode_x86_SUB_imm_to_acc),
        .i_opcode_x86_PUSH_reg_mem_and_reg           (i_opcode_x86_PUSH_reg_mem_and_reg),
        .i_opcode_x86_TEST_reg_mem_and_reg           (i_opcode_x86_TEST_reg_mem_and_reg),
        .i_opcode_x86_TEST_imm_and_reg_mem           (i_opcode_x86_TEST_imm_and_reg_mem),
        .i_opcode_x86_TEST                           (i_opcode_x86_TEST),
        .i_opcode_x86_UD0                            (i_opcode_x86_UD0),
        .i_opcode_x86_UD1                            (i_opcode_x86_UD1),
        .i_opcode_x86_UD2                            (i_opcode_x86_UD2),
        .i_opcode_x86_VERR                           (i_opcode_x86_VERR),
        .i_opcode_x86_VERW                           (i_opcode_x86_VERW),
        .i_opcode_x86_WAIT                           (i_opcode_x86_WAIT),
        .i_opcode_x86_WBINVD                         (i_opcode_x86_WBINVD),
        .i_opcode_x86_WRMSR                          (i_opcode_x86_WRMSR),
        .i_opcode_x86_XADD                           (i_opcode_x86_XADD),
        .i_opcode_x86_XCHG_reg_mem_with_reg          (i_opcode_x86_XCHG_reg_mem_with_reg),
        .i_opcode_x86_XCHG_reg_with_acc_short        (i_opcode_x86_XCHG_reg_with_acc_short),
        .i_opcode_x86_XLAT                           (i_opcode_x86_XLAT),
        .i_opcode_x86_XOR_reg_to_reg_mem             (i_opcode_x86_XOR_reg_to_reg_mem),
        .i_opcode_x86_XOR_reg_mem_to_reg             (i_opcode_x86_XOR_reg_mem_to_reg),
        .i_opcode_x86_XOR_imm_to_reg_mem             (i_opcode_x86_XOR_imm_to_reg_mem),
        .i_opcode_x86_XOR_imm_to_acc                 (i_opcode_x86_XOR_imm_to_acc),
        .o_tttn                                      (field_tttn),
        .o_gpr_reg_index_valid                       (field_gpr_reg_index_valid),
        .o_gpr_reg_index                             (field_gpr_reg_index),
        .o_seg_reg_index_valid                       (field_seg_reg_index_valid),
        .o_seg_reg_index                             (field_seg_reg_index),
        .o_w_valid                                   (field_w_valid),
        .o_w                                         (field_w),
        .o_s_valid                                   (field_s_valid),
        .o_s                                         (field_s),
        .o_eee                                       (field_eee),
        .o_modrm_present                             (field_modrm_present),
        .o_mod                                       (field_mod),
        .o_rm                                        (field_rm),
        .o_imm_size_full                             (field_imm_size_full),
        .o_imm_size_16b                              (field_imm_size_16b),
        .o_imm_size_8b                               (field_imm_size_8b),
        .o_imm_present                               (field_imm_present),
        .o_disp_size_full                            (field_disp_size_full),
        .o_disp_size_8b                              (field_disp_size_8b),
        .o_disp_present                              (field_disp_present),
        .o_opcode_byte_1                             (field_opcode_byte_1),
        .o_opcode_byte_2                             (field_opcode_byte_2),
        .o_opcode_byte_3                             (field_opcode_byte_3),
        .o_decode_error                              (field_decode_error)
    );

    // ModRM module instantiation
    // Address size (CS.D XOR 0x67) selects 16-bit vs 32-bit ModRM/SIB forms.
    // Operand size (CS.D XOR 0x66) selects GPR width for mod=11 / W-bit forms.
    logic effective_adsz32;
    logic effective_opsz32_modrm;
    // Instruction field comparisons.
    wire logic instr_bytes_b0_eq_83         = (i_instruction_bytes[0]        == 8'h83);
    wire logic instr_bytes_b0_bits_1_0_ne_1 = (i_instruction_bytes[0][ 1: 0] != 2'b01);

    wire logic default_opsz_is_32 = (i_default_op_size[0] == `default_operation_size_32);
    assign effective_adsz32       = default_opsz_is_32 ^ i_adsz_override;
    assign effective_opsz32_modrm = default_opsz_is_32 ^ i_opsz_override;
    dec_x86_operand_mod_rm u_modrm (
        .i_mod               (field_mod),
        .i_rm                (field_rm),
        .i_w_present         (field_w_valid),
        .i_w                 (field_w),
        .i_address_size_32   (effective_adsz32),
        .i_operand_size_32   (effective_opsz32_modrm),
        .o_seg_reg_index     (modrm_seg_reg_index),
        .o_base_reg_valid    (modrm_base_reg_valid),
        .o_base_reg_index    (modrm_base_reg_index),
        .o_index_reg_valid   (modrm_index_reg_valid),
        .o_index_reg_index   (modrm_index_reg_index),
        .o_gpr_reg_valid     (modrm_gpr_reg_valid),
        .o_gpr_reg_index     (modrm_gpr_reg_index),
        .o_gpr_reg_bit_width (modrm_gpr_reg_bit_width),
        .o_disp_present      (modrm_disp_present),
        .o_disp_size_8b      (modrm_disp_size_8b),
        .o_disp_size_16b     (modrm_disp_size_16b),
        .o_disp_size_32b     (modrm_disp_size_32b),
        .o_sib_present       (modrm_sib_present)
    );

    // SIB is only meaningful when the opcode actually has a ModR/M byte.
    // Otherwise rel8/imm8 (e.g. Jcc 75 04) can look like mod=00 rm=100 and
    // falsely add a SIB byte to the instruction length (75 04 84 → LEAVE).
    wire logic sib_present_eff = field_modrm_present & modrm_sib_present;

    // SIB module instantiation (only when SIB is present)
    logic [ 7: 0] sib_byte;
    assign sib_byte = i_instruction_bytes[field_opcode_byte_1 ? 2 :
                         field_opcode_byte_2 ? 3 : 4];

    dec_x86_operand_sib u_sib (
        .i_sib_byte        (sib_byte),
        .i_mod_from_modrm  (field_mod),
        .o_scale           (sib_scale),
        .o_seg_reg_index   (sib_seg_reg_index),
        .o_index_reg_valid (sib_index_reg_valid),
        .o_index_reg_index (sib_index_reg_index),
        .o_base_reg_valid  (sib_base_reg_valid),
        .o_base_reg_index  (sib_base_reg_index),
        .o_disp_size_1b    (sib_disp_size_1b),
        .o_disp_size_4b    (sib_disp_size_4b),
        .o_ea_undefined    (sib_ea_undefined)
    );

    // Displacement and immediate size mapping for disp_imm module
    wire logic disp_size_1b = field_disp_size_8b |
                       (field_modrm_present & modrm_disp_size_8b) |
                       (sib_present_eff & sib_disp_size_1b);

    // Combine displacement sizes from field, modrm, and sib.
    // Far JMP/CALL direct: ptr16:16 (opsz16) or ptr16:32 (opsz32 / 0x66 in real mode).
    // Near Jcc/JMP/CALL full displacement follows operand size (rel16 vs rel32).
    // Note: 0x66 must NOT change ModRM address size (that is 0x67) — only opsz here.
    wire logic effective_opsz32 = effective_opsz32_modrm;
    // A0-A3: moffs width follows the address/operand size (2 bytes in 16-bit mode, not 4)
    wire logic acc_moffs_form =
        i_opcode_x86_MOV_mem_to_acc | i_opcode_x86_MOV_acc_to_mem;
    // C8: imm16/id (alloc) plus imm8 (level); alloc selects the displacement lane by operand width
    wire logic enter_form       = i_opcode_x86_ENTER;
    wire logic far_direct_ptr   =
        i_opcode_x86_JMP_to_other_segment_direct |
        i_opcode_x86_CALL_in_other_segment_direct;
    wire logic far_direct_ptr16 = far_direct_ptr & ~effective_opsz32;
    wire logic far_direct_ptr32 = far_direct_ptr &  effective_opsz32;
    wire logic near_rel_full_16 =
        (i_opcode_x86_Jcc_near |
         i_opcode_x86_JMP_to_same_segment_direct |
         i_opcode_x86_CALL_in_same_segment_direct) &
        ~effective_opsz32;

    // Functional block: Classify displacement sizes from ModRM/SIB and opcode form for the operand field decoder.
    // Gate ModRM/SIB displacement sizes — raw mod/rm bits are don't-care
    // when the opcode has no ModRM (e.g. far JMP EA / Jcc rel8).
    wire logic disp_size_2b = (field_modrm_present & modrm_disp_size_16b) |
                       (field_disp_size_full & far_direct_ptr16) |
                       (field_disp_size_full & near_rel_full_16) |
                       (field_disp_size_full & acc_moffs_form & ~effective_adsz32) |
                       (field_disp_size_full & enter_form);
    wire logic disp_size_4b = (field_disp_size_full & ~far_direct_ptr & ~near_rel_full_16 &
                        ~(acc_moffs_form & ~effective_adsz32) &
                        ~enter_form) |
                       (field_disp_size_full & far_direct_ptr32) |
                       (field_modrm_present & modrm_disp_size_32b) |
                       (sib_present_eff & sib_disp_size_4b);

    // 80/82/83 : imm8; 81 : full imm (iw/id). Field marks the whole group as full.
    wire logic alu_grp1_imm_ib =
        (i_opcode_x86_ADC_imm_to_reg_mem |
         i_opcode_x86_ADD_imm_to_reg_mem |
         i_opcode_x86_AND_imm_to_reg_mem |
         i_opcode_x86_CMP_imm_with_reg_mem |
         i_opcode_x86_OR_imm_to_reg_mem |
         i_opcode_x86_SBB_imm_to_reg_mem |
         i_opcode_x86_SUB_imm_to_reg_mem |
         i_opcode_x86_XOR_imm_to_reg_mem) &
        instr_bytes_b0_bits_1_0_ne_1;

    // Acc imm (04/0C/.../A8) and F6 TEST: W=0 → imm8; W=1 → full (iw/id).
    wire logic alu_wbit_imm_ib =
        (i_opcode_x86_ADC_imm_to_acc |
         i_opcode_x86_ADD_imm_to_acc |
         i_opcode_x86_AND_imm_to_acc |
         i_opcode_x86_CMP |
         i_opcode_x86_OR_imm_to_acc |
         i_opcode_x86_SBB_imm_to_acc |
         i_opcode_x86_SUB_imm_to_acc |
         i_opcode_x86_XOR_imm_to_acc |
         i_opcode_x86_TEST |
         i_opcode_x86_TEST_imm_and_reg_mem) &
        ~i_instruction_bytes[0][0];

    // B0–B7 MOV r8,imm8: opcode[3]=0 → imm8 (opsz must NOT promote to imm32).
    // B8–BF MOV r16/r32,imm: opcode[3]=1 → iw/id. C6 vs C7 uses opcode[0] as W.
    wire logic mov_imm_ib =
        (i_opcode_x86_MOV_imm_to_reg & ~i_instruction_bytes[0][3]) |
        (i_opcode_x86_MOV_imm_to_reg_mem & ~i_instruction_bytes[0][0]);

    // 6A PUSH Ib (sign-extended); 68 PUSH Iz (iw/id). Field marks both as full.
    // Without this, 6A consumed 4 imm bytes and skipped real pushes before e820_add,
    // corrupting the stack return address after insert_e820.
    wire logic push_imm_ib = i_opcode_x86_PUSH_imm & i_instruction_bytes[0][1];

    // 6B IMUL r,r/m,Ib; 69 IMUL r,r/m,Iz. Same grouping as PUSH 6A/68.
    wire logic imul_imm_ib = i_opcode_x86_IMUL_reg_mem_with_imm_to_reg & i_instruction_bytes[0][1];

    // Operand-size–dependent immediates (B8–BF, C7, 81, 3D, 68, 69, ...): 66 → iw, else id.
    // Without this, 66 C7 (movw imm16,mem) consumed 4 imm bytes and desynced
    // ivt_init (ADD/CMP/JNE), so EAX never reset to 0x20 for the IRQ loop.
    wire logic imm_opsz = field_imm_size_full & ~alu_grp1_imm_ib & ~alu_wbit_imm_ib &
                      ~mov_imm_ib & ~push_imm_ib & ~imul_imm_ib;

    wire logic imm_size_1b = field_imm_size_8b | alu_grp1_imm_ib | alu_wbit_imm_ib |
                           mov_imm_ib | push_imm_ib | imul_imm_ib;
    wire logic imm_size_2b = field_imm_size_16b | (imm_opsz & ~effective_opsz32);
    wire logic imm_size_opsz32 = imm_opsz & effective_opsz32;
    wire logic imm_size_4b = imm_size_opsz32;
    wire logic imm_size_full = imm_size_opsz32;

    // Disp/imm window starts after opcode (+ ModRM + SIB when present)
    logic [ 7: 0][ 7: 0] disp_imm_instruction_bytes;
    wire logic [ 3: 0] opcode_byte_count    =
        field_opcode_byte_1 ? 4'd1 :
        field_opcode_byte_2 ? 4'd2 :
        field_opcode_byte_3 ? 4'd3 : 4'd1;
    wire logic [ 3: 0] disp_imm_byte_offset =
        opcode_byte_count +
        (field_modrm_present ? 4'd1 : 4'd0) +
        (sib_present_eff ? 4'd1 : 4'd0);

    generate
        genvar gen_disp_imm_bytes_index;
        for (gen_disp_imm_bytes_index = 0; gen_disp_imm_bytes_index < 8; gen_disp_imm_bytes_index++) begin : gen_disp_imm_bytes
            assign disp_imm_instruction_bytes[gen_disp_imm_bytes_index] = i_instruction_bytes[disp_imm_byte_offset + 4'(gen_disp_imm_bytes_index)];
        end
    endgenerate

    dec_x86_operand_disp_imm u_disp_imm (
        .i_instruction_bytes  (disp_imm_instruction_bytes),
        .i_disp_size_1b       (disp_size_1b),
        .i_disp_size_2b       (disp_size_2b),
        .i_disp_size_4b       (disp_size_4b),
        .i_imm_size_1b        (imm_size_1b),
        .i_imm_size_2b        (imm_size_2b),
        .i_imm_size_4b        (imm_size_4b),
        .i_imm_size_full      (imm_size_full),
        .o_disp_value         (disp_imm_disp_value),
        .o_imm_value          (disp_imm_imm_value),
        .o_consume_byte_count (disp_imm_consume_byte_count),
        .o_decode_error       (disp_imm_decode_error)
    );

    // Output assignments
    // Field outputs
    assign o_tttn                = field_tttn;
    assign o_gpr_reg_index_valid = field_gpr_reg_index_valid;
    assign o_gpr_reg_index       = field_gpr_reg_index;
    assign o_seg_reg_index_valid = field_seg_reg_index_valid;
    assign o_seg_reg_index       = field_seg_reg_index;
    assign o_w_valid             = field_w_valid;
    assign o_w                   = field_w;
    assign o_s_valid             = field_s_valid;
    assign o_s                   = field_s;
    assign o_eee                 = field_eee;
    assign o_modrm_present       = field_modrm_present;
    assign o_mod                 = field_mod;
    assign o_rm                  = field_rm;
    assign o_imm_size_full       = field_imm_size_full;
    assign o_imm_size_16b        = field_imm_size_16b;
    assign o_imm_size_8b         = field_imm_size_8b;
    assign o_imm_present         = field_imm_present;
    assign o_disp_size_full      = field_disp_size_full;
    assign o_disp_size_8b        = field_disp_size_8b;
    assign o_disp_present        = field_disp_present;
    assign o_opcode_byte_1       = field_opcode_byte_1;
    assign o_opcode_byte_2       = field_opcode_byte_2;
    assign o_opcode_byte_3       = field_opcode_byte_3;

    // Addressing mode outputs (select between modrm and sib based on sib_present)
    assign o_seg_reg_index_addr  = sib_present_eff ? sib_seg_reg_index : modrm_seg_reg_index;
    assign o_base_reg_valid      = sib_present_eff ? sib_base_reg_valid : modrm_base_reg_valid;
    assign o_base_reg_index      = sib_present_eff ? sib_base_reg_index : modrm_base_reg_index;
    assign o_index_reg_valid     = sib_present_eff ? sib_index_reg_valid : modrm_index_reg_valid;
    assign o_index_reg_index     = sib_present_eff ? sib_index_reg_index : modrm_index_reg_index;
    assign o_gpr_reg_valid       = modrm_gpr_reg_valid;
    assign o_gpr_reg_index_addr  = modrm_gpr_reg_index;
    assign o_gpr_reg_bit_width   = modrm_gpr_reg_bit_width;
    assign o_disp_present_addr   = modrm_disp_present;
    assign o_disp_size_8b_addr   = modrm_disp_size_8b;
    assign o_disp_size_16b       = modrm_disp_size_16b;
    assign o_disp_size_32b       = modrm_disp_size_32b;
    assign o_sib_present         = sib_present_eff;
    assign o_scale               = sib_present_eff ? sib_scale : 2'b00;
    assign o_index_reg_valid_sib = sib_index_reg_valid;
    assign o_index_reg_index_sib = sib_index_reg_index;
    assign o_base_reg_valid_sib  = sib_base_reg_valid;
    assign o_base_reg_index_sib  = sib_base_reg_index;
    assign o_disp_size_1b_sib    = sib_disp_size_1b;
    assign o_disp_size_4b_sib    = sib_disp_size_4b;
    assign o_ea_undefined        = sib_ea_undefined;

    // Displacement and immediate values
    assign o_disp_value = disp_imm_disp_value;
    // 83, 6A and 6B encode a signed byte for a word or dword operand.
    wire logic immediate_sign_extend = instr_bytes_b0_eq_83 || push_imm_ib || imul_imm_ib;
    assign o_imm_value               = immediate_sign_extend ?
                                    {{24{disp_imm_imm_value[7]}}, disp_imm_imm_value[ 7: 0]} :
                                    disp_imm_imm_value;
    // Count ModRM/SIB as well as displacement/immediate bytes
    assign o_consume_byte_count = disp_imm_consume_byte_count +
                                    (field_modrm_present ? 4'd1 : 4'd0) +
                                    (sib_present_eff ? 4'd1 : 4'd0);

    // Aggregate error signals
    assign o_decode_error = field_decode_error | disp_imm_decode_error;

endmodule
