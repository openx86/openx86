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
//  File       : dec_x86_opcode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Baseline x86 opcode decoder producing the one-hot instruction-class signals
//  for the legacy instruction set.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_AAA, o_opcode_x86_AAD,
//  o_opcode_x86_AAM, o_opcode_x86_AAS, o_opcode_x86_ADC_reg_to_reg_mem,
//  o_opcode_x86_ADC_reg_mem_to_reg, o_opcode_x86_ADC_imm_to_reg_mem, among
//  others.
//
//  The module instantiates dec_x86_opcode_186 (u_186), dec_x86_opcode_286
//  (u_286), dec_x86_opcode_386 (u_386), dec_x86_opcode_486 (u_486),
//  dec_x86_opcode_p5 (u_p5) and dec_x86_opcode_p6 (u_p6).
// ============================================================================

module dec_x86_opcode (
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
    output logic              o_opcode_x86_ARPL,                            // adjust_RPL_field_of_selector
    output logic              o_opcode_x86_BOUND,                           // check_array_against_bounds
    output logic              o_opcode_x86_BSF,                             // bit_scan_forward
    output logic              o_opcode_x86_BSR,                             // bit_scan_reverse
    output logic              o_opcode_x86_BSWAP,                           // byte_swap
    output logic              o_opcode_x86_BT_reg_mem_with_imm, // Opcode x86 bt register memory with immediate
    output logic              o_opcode_x86_BT_reg_mem_with_reg, // Opcode x86 bt register memory with register
    output logic              o_opcode_x86_BTC_reg_mem_with_imm, // Opcode x86 btc register memory with immediate
    output logic              o_opcode_x86_BTC_reg_mem_with_reg, // Opcode x86 btc register memory with register
    output logic              o_opcode_x86_BTR_reg_mem_with_imm, // Opcode x86 btr register memory with immediate
    output logic              o_opcode_x86_BTR_reg_mem_with_reg, // Opcode x86 btr register memory with register
    output logic              o_opcode_x86_BTS_reg_mem_with_imm, // Opcode x86 bts register memory with immediate
    output logic              o_opcode_x86_BTS_reg_mem_with_reg, // Opcode x86 bts register memory with register
    output logic              o_opcode_x86_CALL_in_same_segment_direct, // Opcode x86 call in same segment direct
    output logic              o_opcode_x86_CALL_in_same_segment_indirect, // Opcode x86 call in same segment indirect
    output logic              o_opcode_x86_CALL_in_other_segment_direct, // Opcode x86 call in other segment direct
    output logic              o_opcode_x86_CALL_in_other_segment_indirect, // Opcode x86 call in other segment indirect
    output logic              o_opcode_x86_CBW,                             // convert_byte_to_word
    output logic              o_opcode_x86_CDQ,                             // convert_double_word_to_quad_word
    output logic              o_opcode_x86_CLC,                             // carry
    output logic              o_opcode_x86_CLD,                             // dir
    output logic              o_opcode_x86_CLI,                             // int_en
    output logic              o_opcode_x86_CLTS,                            // clear_task_switched_flag
    output logic              o_opcode_x86_CMC,                             // carry
    output logic              o_opcode_x86_CMP_mem_with_reg, // Opcode x86 cmp memory with register
    output logic              o_opcode_x86_CMP_reg_with_mem, // Opcode x86 cmp register with memory
    output logic              o_opcode_x86_CMP_imm_with_reg_mem, // Opcode x86 cmp immediate with register memory
    output logic              o_opcode_x86_CMP_imm_to_acc, // Opcode x86 cmp immediate to accumulator
    output logic              o_opcode_x86_CMPS,                            // compare_string_operands
    output logic              o_opcode_x86_CMPXCHG,                         // compare_and_exchange
    output logic              o_opcode_x86_CPUID,                           // CPU_identification
    output logic              o_opcode_x86_CWD,                             // convert_word_to_double
    output logic              o_opcode_x86_CWDE,                            // convert_word_to_double
    output logic              o_opcode_x86_DAA,                             // decimal_adjust_AL_after_add
    output logic              o_opcode_x86_DAS,                             // decimal_adjust_AL_after_sub
    output logic              o_opcode_x86_DEC_reg_mem, // Opcode x86 decode register memory
    output logic              o_opcode_x86_DEC_reg, // Opcode x86 decode register
    output logic              o_opcode_x86_DIV_acc_by_reg_mem, // Opcode x86 division accumulator by register memory
    output logic              o_opcode_x86_ENTER,                           // enter_procedure
    output logic              o_opcode_x86_HLT,                             // halt
    output logic              o_opcode_x86_IDIV_acc_by_reg_mem, // Opcode x86 idiv accumulator by register memory
    output logic              o_opcode_x86_IMUL_acc_with_reg_mem, // Opcode x86 imul accumulator with register memory
    output logic              o_opcode_x86_IMUL_reg_with_reg_mem, // Opcode x86 imul register with register memory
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
    output logic              o_opcode_x86_INVD,                            // invalidate_cache
    output logic              o_opcode_x86_INVLPG,                          // invalidate_TLB_entry
    output logic              o_opcode_x86_INVPCID,                         // invalidate_process_ctx_id_without_pfx_operand_size
    output logic              o_opcode_x86_IRET,                            // interrupt_return
    output logic              o_opcode_x86_Jcc_short,                       // jump_if_cond_is_met
    output logic              o_opcode_x86_Jcc_near,                        // jump_if_cond_is_met
    output logic              o_opcode_x86_JCXZ,                            // jump_on_CX_zero
    output logic              o_opcode_x86_JMP_to_same_segment_short, // Opcode x86 jump to same segment short
    output logic              o_opcode_x86_JMP_to_same_segment_direct, // Opcode x86 jump to same segment direct
    output logic              o_opcode_x86_JMP_to_same_segment_indirect, // Opcode x86 jump to same segment indirect
    output logic              o_opcode_x86_JMP_to_other_segment_direct, // Opcode x86 jump to other segment direct
    output logic              o_opcode_x86_JMP_to_other_segment_indirect, // Opcode x86 jump to other segment indirect
    output logic              o_opcode_x86_LAHF,                            // load_flags_to_ah
    output logic              o_opcode_x86_LAR,                             // load_access_rights_byte
    output logic              o_opcode_x86_LDS,                             // load_pointer_to_DS
    output logic              o_opcode_x86_LEA,                             // load_effective_address_to_reg
    output logic              o_opcode_x86_LEAVE,                           // high_level_procedure_exit
    output logic              o_opcode_x86_LES,                             // load_pointer_to_ES
    output logic              o_opcode_x86_LFS,                             // load_pointer_to_FS
    output logic              o_opcode_x86_LGDT,                            // load_global_descriptor_table_reg
    output logic              o_opcode_x86_LGS,                             // load_pointer_to_GS
    output logic              o_opcode_x86_LIDT,                            // load_interrupt_descriptor_table_reg
    output logic              o_opcode_x86_LLDT,                            // load_local_descriptor_table_reg
    output logic              o_opcode_x86_LMSW,                            // load_status_word
    output logic              o_opcode_x86_LODS,                            // load_string_operand
    output logic              o_opcode_x86_LOOP,                            // count
    output logic              o_opcode_x86_LOOPZ,                           // count_while_zero
    output logic              o_opcode_x86_LOOPNZ,                          // count_while_not_zero
    output logic              o_opcode_x86_LSL,                             // load_segment_limit
    output logic              o_opcode_x86_LSS,                             // load_pointer_to_SS
    output logic              o_opcode_x86_LTR,                             // load_task_register
    output logic              o_opcode_x86_MOV_reg_to_reg_mem, // Opcode x86 mov register to register memory
    output logic              o_opcode_x86_MOV_reg_mem_to_reg, // Opcode x86 mov register memory to register
    output logic              o_opcode_x86_MOV_imm_to_reg_mem, // Opcode x86 mov immediate to register memory
    output logic              o_opcode_x86_MOV_imm_to_reg, // Opcode x86 mov immediate to register
    output logic              o_opcode_x86_MOV_mem_to_acc, // Opcode x86 mov memory to accumulator
    output logic              o_opcode_x86_MOV_acc_to_mem, // Opcode x86 mov accumulator to memory
    output logic              o_opcode_x86_MOV_CR_from_reg, // Opcode x86 mov control register from register
    output logic              o_opcode_x86_MOV_reg_from_CR, // Opcode x86 mov register from control register
    output logic              o_opcode_x86_MOV_DR_from_reg, // Opcode x86 mov debug register from register
    output logic              o_opcode_x86_MOV_reg_from_DR, // Opcode x86 mov register from debug register
    output logic              o_opcode_x86_MOV_TR_from_reg, // Opcode x86 mov tr from register
    output logic              o_opcode_x86_MOV_reg_from_TR, // Opcode x86 mov register from tr
    output logic              o_opcode_x86_MOV_reg_mem_to_sreg, // Opcode x86 mov register memory to segment register
    output logic              o_opcode_x86_MOV_sreg_to_reg_mem, // Opcode x86 mov segment register to register memory
    output logic              o_opcode_x86_MOVBE_reg_mem_to_reg,            // move_data_after_swapping_bytes
    output logic              o_opcode_x86_MOVBE_reg_to_reg_mem,            // move_data_after_swapping_bytes
    output logic              o_opcode_x86_MOVS,                            // move_data_from_string_to_string
    output logic              o_opcode_x86_MOVSX_reg_mem_to_reg,            // move_with_sign_extend
    output logic              o_opcode_x86_MOVZX_reg_mem_to_reg,            // move_with_zero_extend
    output logic              o_opcode_x86_MUL_acc_with_reg_mem, // Opcode x86 multiplication accumulator with register memory
    output logic              o_opcode_x86_NEG,                             // two_s_complement_negation
    output logic              o_opcode_x86_NOP,                             // no_operation
    output logic              o_opcode_x86_NOP_multibyte,                   // no_operation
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
    output logic              o_opcode_x86_POP_sreg_3, // Opcode x86 pop segment register 3
    output logic              o_opcode_x86_POPA,                            // popa_gpr
    output logic              o_opcode_x86_POPF,                            // popf_flags
    output logic              o_opcode_x86_PUSH_reg_mem, // Opcode x86 push register memory
    output logic              o_opcode_x86_PUSH_reg, // Opcode x86 push register
    output logic              o_opcode_x86_PUSH_sreg_2, // Opcode x86 push segment register 2
    output logic              o_opcode_x86_PUSH_sreg_3, // Opcode x86 push segment register 3
    output logic              o_opcode_x86_PUSH_imm, // Opcode x86 push immediate
    output logic              o_opcode_x86_PUSHA,                           // pusha_gpr
    output logic              o_opcode_x86_PUSHF,                           // pushf_flags
    output logic              o_opcode_x86_RCL_reg_mem_by_1, // Opcode x86 rcl register memory by 1
    output logic              o_opcode_x86_RCL_reg_mem_by_CL, // Opcode x86 rcl register memory by count low
    output logic              o_opcode_x86_RCL_reg_mem_by_imm, // Opcode x86 rcl register memory by immediate
    output logic              o_opcode_x86_RCR_reg_mem_by_1, // Opcode x86 rcr register memory by 1
    output logic              o_opcode_x86_RCR_reg_mem_by_CL, // Opcode x86 rcr register memory by count low
    output logic              o_opcode_x86_RCR_reg_mem_by_imm, // Opcode x86 rcr register memory by immediate
    output logic              o_opcode_x86_RDMSR,                           // read_from_model_specific_reg
    output logic              o_opcode_x86_RDPMC,                           // read_performance_monitoring_counters
    output logic              o_opcode_x86_RDTSC,                           // read_time_stamp_counter
    output logic              o_opcode_x86_RDTSCP,                          // read_time_stamp_counter_and_processor_id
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
    output logic              o_opcode_x86_RSM,                             // resume_from_system_management_mode
    output logic              o_opcode_x86_SAHF,                            // store_ah_to_flags
    output logic              o_opcode_x86_SAR_reg_mem_by_1, // Opcode x86 sar register memory by 1
    output logic              o_opcode_x86_SAR_reg_mem_by_CL, // Opcode x86 sar register memory by count low
    output logic              o_opcode_x86_SAR_reg_mem_by_imm, // Opcode x86 sar register memory by immediate
    output logic              o_opcode_x86_SBB_reg_to_reg_mem, // Opcode x86 sbb register to register memory
    output logic              o_opcode_x86_SBB_reg_mem_to_reg, // Opcode x86 sbb register memory to register
    output logic              o_opcode_x86_SBB_imm_to_reg_mem, // Opcode x86 sbb immediate to register memory
    output logic              o_opcode_x86_SBB_imm_to_acc, // Opcode x86 sbb immediate to accumulator
    output logic              o_opcode_x86_SCAS,                            // scan_string
    output logic              o_opcode_x86_SETcc,                           // byte_set_on_condition
    output logic              o_opcode_x86_SGDT,                            // store_global_descriptor_table_register
    output logic              o_opcode_x86_SHL_reg_mem_by_1, // Opcode x86 shl register memory by 1
    output logic              o_opcode_x86_SHL_reg_mem_by_CL, // Opcode x86 shl register memory by count low
    output logic              o_opcode_x86_SHL_reg_mem_by_imm, // Opcode x86 shl register memory by immediate
    output logic              o_opcode_x86_SHLD_reg_mem_by_imm, // Opcode x86 shld register memory by immediate
    output logic              o_opcode_x86_SHLD_reg_mem_by_CL, // Opcode x86 shld register memory by count low
    output logic              o_opcode_x86_SHR_reg_mem_by_1, // Opcode x86 shr register memory by 1
    output logic              o_opcode_x86_SHR_reg_mem_by_CL, // Opcode x86 shr register memory by count low
    output logic              o_opcode_x86_SHR_reg_mem_by_imm, // Opcode x86 shr register memory by immediate
    output logic              o_opcode_x86_SHRD_reg_mem_by_imm, // Opcode x86 shrd register memory by immediate
    output logic              o_opcode_x86_SHRD_reg_mem_by_CL, // Opcode x86 shrd register memory by count low
    output logic              o_opcode_x86_SIDT,                            // store_interrupt_descriptor_table_register
    output logic              o_opcode_x86_SLDT,                            // store_local_descriptor_table_register
    output logic              o_opcode_x86_SMSW,                            // store_machine_status_word
    output logic              o_opcode_x86_STC,                             // carry
    output logic              o_opcode_x86_STD,                             // dir
    output logic              o_opcode_x86_STI,                             // int_en
    output logic              o_opcode_x86_STOS,                            // store_string_data
    output logic              o_opcode_x86_STR,                             // store_task_register
    output logic              o_opcode_x86_SUB_reg_to_reg_mem, // Opcode x86 subtraction register to register memory
    output logic              o_opcode_x86_SUB_reg_mem_to_reg, // Opcode x86 subtraction register memory to register
    output logic              o_opcode_x86_SUB_imm_to_reg_mem, // Opcode x86 subtraction immediate to register memory
    output logic              o_opcode_x86_SUB_imm_to_acc, // Opcode x86 subtraction immediate to accumulator
    output logic              o_opcode_x86_TEST_reg_mem_and_reg, // Opcode x86 test register memory and register
    output logic              o_opcode_x86_TEST_imm_and_reg_mem, // Opcode x86 test immediate and register memory
    output logic              o_opcode_x86_TEST_imm_to_acc, // Opcode x86 test immediate to accumulator
    output logic              o_opcode_x86_UD0,                             // undefined_instruction
    output logic              o_opcode_x86_UD1,                             // undefined_instruction
    output logic              o_opcode_x86_UD2,                             // undefined_instruction
    output logic              o_opcode_x86_VERR,                            // verify_a_segment_for_reading
    output logic              o_opcode_x86_VERW,                            // verify_a_segment_for_writing
    output logic              o_opcode_x86_WAIT,                            // wait
    output logic              o_opcode_x86_WBINVD,                          // writeback_and_invalidate_data_cache
    output logic              o_opcode_x86_WRMSR,                           // write_to_model_specific_register
    output logic              o_opcode_x86_XADD,                            // exchange_and_add
    output logic              o_opcode_x86_XCHG_reg_mem_with_reg, // Opcode x86 xchg register memory with register
    output logic              o_opcode_x86_XCHG_reg_with_acc_short, // Opcode x86 xchg register with accumulator short
    output logic              o_opcode_x86_XLAT,                            // table_look_up_translation
    output logic              o_opcode_x86_XOR_reg_to_reg_mem, // Opcode x86 xor register to register memory
    output logic              o_opcode_x86_XOR_reg_mem_to_reg, // Opcode x86 xor register memory to register
    output logic              o_opcode_x86_XOR_imm_to_reg_mem, // Opcode x86 xor immediate to register memory
    output logic              o_opcode_x86_XOR_imm_to_acc, // Opcode x86 xor immediate to accumulator
    output logic              o_opcode_x86_CMOVcc,                          // conditional_move
    output logic              o_opcode_x86_CMPXCHG8B,                       // compare_and_exchange_8_bytes
    output logic              o_opcode_x86_SYSENTER,                        // fast_system_call
    output logic              o_opcode_x86_SYSEXIT,                         // fast_system_return
    output logic              o_opcode_x86_FXSAVE,                          // save_FPU_MMX_state
    output logic              o_opcode_x86_FXRSTOR,                         // restore_FPU_MMX_state
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

/* verilator lint_off PINMISSING */
    // Instantiate generation-scoped sub-modules
    dec_x86_opcode_186 u_186 (
        .i_instruction                               (i_instruction),
        .o_opcode_x86_AAA                            (o_opcode_x86_AAA),
        .o_opcode_x86_AAD                            (o_opcode_x86_AAD),
        .o_opcode_x86_AAM                            (o_opcode_x86_AAM),
        .o_opcode_x86_AAS                            (o_opcode_x86_AAS),
        .o_opcode_x86_ADC_reg_to_reg_mem             (o_opcode_x86_ADC_reg_to_reg_mem),
        .o_opcode_x86_ADC_reg_mem_to_reg             (o_opcode_x86_ADC_reg_mem_to_reg),
        .o_opcode_x86_ADC_imm_to_reg_mem             (o_opcode_x86_ADC_imm_to_reg_mem),
        .o_opcode_x86_ADC_imm_to_acc                 (o_opcode_x86_ADC_imm_to_acc),
        .o_opcode_x86_ADD_reg_to_reg_mem             (o_opcode_x86_ADD_reg_to_reg_mem),
        .o_opcode_x86_ADD_reg_mem_to_reg             (o_opcode_x86_ADD_reg_mem_to_reg),
        .o_opcode_x86_ADD_imm_to_reg_mem             (o_opcode_x86_ADD_imm_to_reg_mem),
        .o_opcode_x86_ADD_imm_to_acc                 (o_opcode_x86_ADD_imm_to_acc),
        .o_opcode_x86_AND_reg_to_reg_mem             (o_opcode_x86_AND_reg_to_reg_mem),
        .o_opcode_x86_AND_reg_mem_to_reg             (o_opcode_x86_AND_reg_mem_to_reg),
        .o_opcode_x86_AND_imm_to_reg_mem             (o_opcode_x86_AND_imm_to_reg_mem),
        .o_opcode_x86_AND_imm_to_acc                 (o_opcode_x86_AND_imm_to_acc),
        .o_opcode_x86_BOUND                          (o_opcode_x86_BOUND),
        .o_opcode_x86_CALL_in_same_segment_direct    (o_opcode_x86_CALL_in_same_segment_direct),
        .o_opcode_x86_CALL_in_same_segment_indirect  (o_opcode_x86_CALL_in_same_segment_indirect),
        .o_opcode_x86_CALL_in_other_segment_direct   (o_opcode_x86_CALL_in_other_segment_direct),
        .o_opcode_x86_CALL_in_other_segment_indirect (o_opcode_x86_CALL_in_other_segment_indirect),
        .o_opcode_x86_CBW                            (o_opcode_x86_CBW),
        .o_opcode_x86_CLC                            (o_opcode_x86_CLC),
        .o_opcode_x86_CLD                            (o_opcode_x86_CLD),
        .o_opcode_x86_CLI                            (o_opcode_x86_CLI),
        .o_opcode_x86_CMC                            (o_opcode_x86_CMC),
        .o_opcode_x86_CMP_mem_with_reg               (o_opcode_x86_CMP_mem_with_reg),
        .o_opcode_x86_CMP_reg_with_mem               (o_opcode_x86_CMP_reg_with_mem),
        .o_opcode_x86_CMP_imm_with_reg_mem           (o_opcode_x86_CMP_imm_with_reg_mem),
        .o_opcode_x86_CMP_imm_to_acc                 (o_opcode_x86_CMP_imm_to_acc),
        .o_opcode_x86_CMPS                           (o_opcode_x86_CMPS),
        .o_opcode_x86_CWD                            (o_opcode_x86_CWD),
        .o_opcode_x86_DAA                            (o_opcode_x86_DAA),
        .o_opcode_x86_DAS                            (o_opcode_x86_DAS),
        .o_opcode_x86_DEC_reg_mem                    (o_opcode_x86_DEC_reg_mem),
        .o_opcode_x86_DEC_reg                        (o_opcode_x86_DEC_reg),
        .o_opcode_x86_DIV_acc_by_reg_mem             (o_opcode_x86_DIV_acc_by_reg_mem),
        .o_opcode_x86_HLT                            (o_opcode_x86_HLT),
        .o_opcode_x86_IDIV_acc_by_reg_mem            (o_opcode_x86_IDIV_acc_by_reg_mem),
        .o_opcode_x86_IMUL_acc_with_reg_mem          (o_opcode_x86_IMUL_acc_with_reg_mem),
        .o_opcode_x86_IMUL_reg_mem_with_imm_to_reg   (o_opcode_x86_IMUL_reg_mem_with_imm_to_reg),
        .o_opcode_x86_IN_port_fixed                  (o_opcode_x86_IN_port_fixed),
        .o_opcode_x86_IN_port_variable               (o_opcode_x86_IN_port_variable),
        .o_opcode_x86_INC_reg_mem                    (o_opcode_x86_INC_reg_mem),
        .o_opcode_x86_INC_reg                        (o_opcode_x86_INC_reg),
        .o_opcode_x86_INS                            (o_opcode_x86_INS),
        .o_opcode_str_w                              (o_opcode_str_w),
        .o_opcode_x86_INT_n                          (o_opcode_x86_INT_n),
        .o_opcode_x86_INT_3                          (o_opcode_x86_INT_3),
        .o_opcode_x86_INT_4                          (o_opcode_x86_INT_4),
        .o_opcode_x86_IRET                           (o_opcode_x86_IRET),
        .o_opcode_x86_Jcc_short                      (o_opcode_x86_Jcc_short),
        .o_opcode_x86_JCXZ                           (o_opcode_x86_JCXZ),
        .o_opcode_x86_JMP_to_same_segment_short      (o_opcode_x86_JMP_to_same_segment_short),
        .o_opcode_x86_JMP_to_same_segment_direct     (o_opcode_x86_JMP_to_same_segment_direct),
        .o_opcode_x86_JMP_to_same_segment_indirect   (o_opcode_x86_JMP_to_same_segment_indirect),
        .o_opcode_x86_JMP_to_other_segment_direct    (o_opcode_x86_JMP_to_other_segment_direct),
        .o_opcode_x86_JMP_to_other_segment_indirect  (o_opcode_x86_JMP_to_other_segment_indirect),
        .o_opcode_x86_LAHF                           (o_opcode_x86_LAHF),
        .o_opcode_x86_LDS                            (o_opcode_x86_LDS),
        .o_opcode_x86_LEA                            (o_opcode_x86_LEA),
        .o_opcode_x86_ENTER                          (o_opcode_x86_ENTER),
        .o_opcode_x86_LEAVE                          (o_opcode_x86_LEAVE),
        .o_opcode_x86_LES                            (o_opcode_x86_LES),
        .o_opcode_x86_LODS                           (o_opcode_x86_LODS),
        .o_opcode_x86_LOOP                           (o_opcode_x86_LOOP),
        .o_opcode_x86_LOOPZ                          (o_opcode_x86_LOOPZ),
        .o_opcode_x86_LOOPNZ                         (o_opcode_x86_LOOPNZ),
        .o_opcode_x86_MOV_reg_to_reg_mem             (o_opcode_x86_MOV_reg_to_reg_mem),
        .o_opcode_x86_MOV_reg_mem_to_reg             (o_opcode_x86_MOV_reg_mem_to_reg),
        .o_opcode_x86_MOV_imm_to_reg_mem             (o_opcode_x86_MOV_imm_to_reg_mem),
        .o_opcode_x86_MOV_imm_to_reg                 (o_opcode_x86_MOV_imm_to_reg),
        .o_opcode_x86_MOV_mem_to_acc                 (o_opcode_x86_MOV_mem_to_acc),
        .o_opcode_x86_MOV_acc_to_mem                 (o_opcode_x86_MOV_acc_to_mem),
        .o_opcode_x86_MOV_reg_mem_to_sreg            (o_opcode_x86_MOV_reg_mem_to_sreg),
        .o_opcode_x86_MOV_sreg_to_reg_mem            (o_opcode_x86_MOV_sreg_to_reg_mem),
        .o_opcode_x86_MOVS                           (o_opcode_x86_MOVS),
        .o_opcode_x86_MUL_acc_with_reg_mem           (o_opcode_x86_MUL_acc_with_reg_mem),
        .o_opcode_x86_NEG                            (o_opcode_x86_NEG),
        .o_opcode_x86_NOP                            (o_opcode_x86_NOP),
        .o_opcode_x86_NOT                            (o_opcode_x86_NOT),
        .o_opcode_x86_OR_reg_to_reg_mem              (o_opcode_x86_OR_reg_to_reg_mem),
        .o_opcode_x86_OR_reg_mem_to_reg              (o_opcode_x86_OR_reg_mem_to_reg),
        .o_opcode_x86_OR_imm_to_reg_mem              (o_opcode_x86_OR_imm_to_reg_mem),
        .o_opcode_x86_OR_imm_to_acc                  (o_opcode_x86_OR_imm_to_acc),
        .o_opcode_x86_OUT_port_fixed                 (o_opcode_x86_OUT_port_fixed),
        .o_opcode_x86_OUT_port_variable              (o_opcode_x86_OUT_port_variable),
        .o_opcode_x86_OUTS                           (o_opcode_x86_OUTS),
        .o_opcode_x86_POP_reg_mem                    (o_opcode_x86_POP_reg_mem),
        .o_opcode_x86_POP_reg                        (o_opcode_x86_POP_reg),
        .o_opcode_x86_POP_sreg_2                     (o_opcode_x86_POP_sreg_2),
        .o_opcode_x86_POPA                           (o_opcode_x86_POPA),
        .o_opcode_x86_POPF                           (o_opcode_x86_POPF),
        .o_opcode_x86_PUSH_reg_mem                   (o_opcode_x86_PUSH_reg_mem),
        .o_opcode_x86_PUSH_reg                       (o_opcode_x86_PUSH_reg),
        .o_opcode_x86_PUSH_sreg_2                    (o_opcode_x86_PUSH_sreg_2),
        .o_opcode_x86_PUSH_imm                       (o_opcode_x86_PUSH_imm),
        .o_opcode_x86_PUSHA                          (o_opcode_x86_PUSHA),
        .o_opcode_x86_PUSHF                          (o_opcode_x86_PUSHF),
        .o_opcode_x86_RCL_reg_mem_by_1               (o_opcode_x86_RCL_reg_mem_by_1),
        .o_opcode_x86_RCL_reg_mem_by_CL              (o_opcode_x86_RCL_reg_mem_by_CL),
        .o_opcode_x86_RCL_reg_mem_by_imm             (o_opcode_x86_RCL_reg_mem_by_imm),
        .o_opcode_x86_RCR_reg_mem_by_1               (o_opcode_x86_RCR_reg_mem_by_1),
        .o_opcode_x86_RCR_reg_mem_by_CL              (o_opcode_x86_RCR_reg_mem_by_CL),
        .o_opcode_x86_RCR_reg_mem_by_imm             (o_opcode_x86_RCR_reg_mem_by_imm),
        .o_opcode_x86_RET_near                       (o_opcode_x86_RET_near),
        .o_opcode_x86_RET_near_imm                   (o_opcode_x86_RET_near_imm),
        .o_opcode_x86_RET_far                        (o_opcode_x86_RET_far),
        .o_opcode_x86_RET_far_imm                    (o_opcode_x86_RET_far_imm),
        .o_opcode_x86_ROL_reg_mem_by_1               (o_opcode_x86_ROL_reg_mem_by_1),
        .o_opcode_x86_ROL_reg_mem_by_CL              (o_opcode_x86_ROL_reg_mem_by_CL),
        .o_opcode_x86_ROL_reg_mem_by_imm             (o_opcode_x86_ROL_reg_mem_by_imm),
        .o_opcode_x86_ROR_reg_mem_by_1               (o_opcode_x86_ROR_reg_mem_by_1),
        .o_opcode_x86_ROR_reg_mem_by_CL              (o_opcode_x86_ROR_reg_mem_by_CL),
        .o_opcode_x86_ROR_reg_mem_by_imm             (o_opcode_x86_ROR_reg_mem_by_imm),
        .o_opcode_x86_SAHF                           (o_opcode_x86_SAHF),
        .o_opcode_x86_SAR_reg_mem_by_1               (o_opcode_x86_SAR_reg_mem_by_1),
        .o_opcode_x86_SAR_reg_mem_by_CL              (o_opcode_x86_SAR_reg_mem_by_CL),
        .o_opcode_x86_SAR_reg_mem_by_imm             (o_opcode_x86_SAR_reg_mem_by_imm),
        .o_opcode_x86_SBB_reg_to_reg_mem             (o_opcode_x86_SBB_reg_to_reg_mem),
        .o_opcode_x86_SBB_reg_mem_to_reg             (o_opcode_x86_SBB_reg_mem_to_reg),
        .o_opcode_x86_SBB_imm_to_reg_mem             (o_opcode_x86_SBB_imm_to_reg_mem),
        .o_opcode_x86_SBB_imm_to_acc                 (o_opcode_x86_SBB_imm_to_acc),
        .o_opcode_x86_SCAS                           (o_opcode_x86_SCAS),
        .o_opcode_x86_SHL_reg_mem_by_1               (o_opcode_x86_SHL_reg_mem_by_1),
        .o_opcode_x86_SHL_reg_mem_by_CL              (o_opcode_x86_SHL_reg_mem_by_CL),
        .o_opcode_x86_SHL_reg_mem_by_imm             (o_opcode_x86_SHL_reg_mem_by_imm),
        .o_opcode_x86_SHR_reg_mem_by_1               (o_opcode_x86_SHR_reg_mem_by_1),
        .o_opcode_x86_SHR_reg_mem_by_CL              (o_opcode_x86_SHR_reg_mem_by_CL),
        .o_opcode_x86_SHR_reg_mem_by_imm             (o_opcode_x86_SHR_reg_mem_by_imm),
        .o_opcode_x86_STC                            (o_opcode_x86_STC),
        .o_opcode_x86_STD                            (o_opcode_x86_STD),
        .o_opcode_x86_STI                            (o_opcode_x86_STI),
        .o_opcode_x86_STOS                           (o_opcode_x86_STOS),
        .o_opcode_x86_SUB_reg_to_reg_mem             (o_opcode_x86_SUB_reg_to_reg_mem),
        .o_opcode_x86_SUB_reg_mem_to_reg             (o_opcode_x86_SUB_reg_mem_to_reg),
        .o_opcode_x86_SUB_imm_to_reg_mem             (o_opcode_x86_SUB_imm_to_reg_mem),
        .o_opcode_x86_SUB_imm_to_acc                 (o_opcode_x86_SUB_imm_to_acc),
        .o_opcode_x86_TEST_reg_mem_and_reg           (o_opcode_x86_TEST_reg_mem_and_reg),
        .o_opcode_x86_TEST_imm_and_reg_mem           (o_opcode_x86_TEST_imm_and_reg_mem),
        .o_opcode_x86_TEST_imm_to_acc                (o_opcode_x86_TEST_imm_to_acc),
        .o_opcode_x86_WAIT                           (o_opcode_x86_WAIT),
        .o_opcode_x86_XCHG_reg_mem_with_reg          (o_opcode_x86_XCHG_reg_mem_with_reg),
        .o_opcode_x86_XCHG_reg_with_acc_short        (o_opcode_x86_XCHG_reg_with_acc_short),
        .o_opcode_x86_XLAT                           (o_opcode_x86_XLAT),
        .o_opcode_x86_XOR_reg_to_reg_mem             (o_opcode_x86_XOR_reg_to_reg_mem),
        .o_opcode_x86_XOR_reg_mem_to_reg             (o_opcode_x86_XOR_reg_mem_to_reg),
        .o_opcode_x86_XOR_imm_to_reg_mem             (o_opcode_x86_XOR_imm_to_reg_mem),
        .o_opcode_x86_XOR_imm_to_acc                 (o_opcode_x86_XOR_imm_to_acc)
    );

    dec_x86_opcode_286 u_286 (
        .i_instruction     (i_instruction),
        .o_opcode_x86_ARPL (o_opcode_x86_ARPL),
        .o_opcode_x86_CLTS (o_opcode_x86_CLTS),
        .o_opcode_x86_LGDT (o_opcode_x86_LGDT),
        .o_opcode_x86_SGDT (o_opcode_x86_SGDT),
        .o_opcode_x86_LIDT (o_opcode_x86_LIDT),
        .o_opcode_x86_SIDT (o_opcode_x86_SIDT),
        .o_opcode_x86_LLDT (o_opcode_x86_LLDT),
        .o_opcode_x86_SLDT (o_opcode_x86_SLDT),
        .o_opcode_x86_LMSW (o_opcode_x86_LMSW),
        .o_opcode_x86_SMSW (o_opcode_x86_SMSW),
        .o_opcode_x86_LTR  (o_opcode_x86_LTR),
        .o_opcode_x86_STR  (o_opcode_x86_STR),
        .o_opcode_x86_LAR  (o_opcode_x86_LAR),
        .o_opcode_x86_LSL  (o_opcode_x86_LSL),
        .o_opcode_x86_VERR (o_opcode_x86_VERR),
        .o_opcode_x86_VERW (o_opcode_x86_VERW)
    );

    dec_x86_opcode_386 u_386 (
        .i_instruction                      (i_instruction),
        .o_opcode_x86_BSF                   (o_opcode_x86_BSF),
        .o_opcode_x86_BSR                   (o_opcode_x86_BSR),
        .o_opcode_x86_BT_reg_mem_with_imm   (o_opcode_x86_BT_reg_mem_with_imm),
        .o_opcode_x86_BT_reg_mem_with_reg   (o_opcode_x86_BT_reg_mem_with_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm  (o_opcode_x86_BTC_reg_mem_with_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg  (o_opcode_x86_BTC_reg_mem_with_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm  (o_opcode_x86_BTR_reg_mem_with_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg  (o_opcode_x86_BTR_reg_mem_with_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm  (o_opcode_x86_BTS_reg_mem_with_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg  (o_opcode_x86_BTS_reg_mem_with_reg),
        .o_opcode_x86_CDQ                   (o_opcode_x86_CDQ),
        .o_opcode_x86_CWDE                  (o_opcode_x86_CWDE),
        .o_opcode_x86_Jcc_near              (o_opcode_x86_Jcc_near),
        .o_opcode_x86_LFS                   (o_opcode_x86_LFS),
        .o_opcode_x86_LGS                   (o_opcode_x86_LGS),
        .o_opcode_x86_LSS                   (o_opcode_x86_LSS),
        .o_opcode_x86_MOVSX_reg_mem_to_reg  (o_opcode_x86_MOVSX_reg_mem_to_reg),
        .o_opcode_x86_MOVZX_reg_mem_to_reg  (o_opcode_x86_MOVZX_reg_mem_to_reg),
        .o_opcode_x86_MOV_CR_from_reg       (o_opcode_x86_MOV_CR_from_reg),
        .o_opcode_x86_MOV_reg_from_CR       (o_opcode_x86_MOV_reg_from_CR),
        .o_opcode_x86_MOV_DR_from_reg       (o_opcode_x86_MOV_DR_from_reg),
        .o_opcode_x86_MOV_reg_from_DR       (o_opcode_x86_MOV_reg_from_DR),
        .o_opcode_x86_MOV_TR_from_reg       (o_opcode_x86_MOV_TR_from_reg),
        .o_opcode_x86_MOV_reg_from_TR       (o_opcode_x86_MOV_reg_from_TR),
        .o_opcode_x86_POP_sreg_3            (o_opcode_x86_POP_sreg_3),
        .o_opcode_x86_PUSH_sreg_3           (o_opcode_x86_PUSH_sreg_3),
        .o_opcode_x86_SETcc                 (o_opcode_x86_SETcc),
        .o_opcode_x86_SHLD_reg_mem_by_imm   (o_opcode_x86_SHLD_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL    (o_opcode_x86_SHLD_reg_mem_by_CL),
        .o_opcode_x86_SHRD_reg_mem_by_imm   (o_opcode_x86_SHRD_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL    (o_opcode_x86_SHRD_reg_mem_by_CL),
        .o_opcode_x86_IMUL_reg_with_reg_mem (o_opcode_x86_IMUL_reg_with_reg_mem)
    );

    dec_x86_opcode_486 u_486 (
        .i_instruction        (i_instruction),
        .o_opcode_x86_BSWAP   (o_opcode_x86_BSWAP),
        .o_opcode_x86_CMPXCHG (o_opcode_x86_CMPXCHG),
        .o_opcode_x86_CPUID   (o_opcode_x86_CPUID),
        .o_opcode_x86_INVD    (o_opcode_x86_INVD),
        .o_opcode_x86_INVLPG  (o_opcode_x86_INVLPG),
        .o_opcode_x86_WBINVD  (o_opcode_x86_WBINVD),
        .o_opcode_x86_XADD    (o_opcode_x86_XADD),
        .o_opcode_x86_UD2     (o_opcode_x86_UD2)
    );

    dec_x86_opcode_p5 u_p5 (
        .i_instruction      (i_instruction),
        .o_opcode_x86_RDTSC (o_opcode_x86_RDTSC),
        .o_opcode_x86_RDMSR (o_opcode_x86_RDMSR),
        .o_opcode_x86_WRMSR (o_opcode_x86_WRMSR),
        .o_opcode_x86_RSM   (o_opcode_x86_RSM)
    );

    dec_x86_opcode_p6 u_p6 (
        .i_instruction                     (i_instruction),
        .o_opcode_x86_CMOVcc               (o_opcode_x86_CMOVcc),
        .o_opcode_x86_CMPXCHG8B            (o_opcode_x86_CMPXCHG8B),
        .o_opcode_x86_SYSENTER             (o_opcode_x86_SYSENTER),
        .o_opcode_x86_SYSEXIT              (o_opcode_x86_SYSEXIT),
        .o_opcode_x86_FXSAVE               (o_opcode_x86_FXSAVE),
        .o_opcode_x86_FXRSTOR              (o_opcode_x86_FXRSTOR),
        .o_opcode_x86_RDPMC                (o_opcode_x86_RDPMC),
        .o_opcode_x86_RDTSCP               (o_opcode_x86_RDTSCP),
        .o_opcode_x86_NOP_multibyte        (o_opcode_x86_NOP_multibyte),
        .o_opcode_x86_UD0                  (o_opcode_x86_UD0),
        .o_opcode_x86_UD1                  (o_opcode_x86_UD1),
        .o_opcode_x86_MOVBE_reg_mem_to_reg (o_opcode_x86_MOVBE_reg_mem_to_reg),
        .o_opcode_x86_MOVBE_reg_to_reg_mem (o_opcode_x86_MOVBE_reg_to_reg_mem),
        .o_opcode_x86_INVPCID              (o_opcode_x86_INVPCID)
    );

endmodule
