// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : dec_x86_opcode_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify key hit flags of top-level x86 opcode decode
//    - Verify decode of NOP/CMOVcc/CMPXCHG8B/SYSENTER
//  Test Flow:
//    1. Apply the corresponding instruction bytes
//    2. Check the relevant opcode hit flags
//    3. Summarize and report a conclusion
//  Key Checkpoints:
//    - Each key instruction hits correctly
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_AAA_ASCII_adjust_after_add;
    logic o_opcode_x86_AAD_ASCII_AX_before_div;
    logic o_opcode_x86_AAM_ASCII_AX_after_mul;
    logic o_opcode_x86_AAS_ASCII_adjust_after_sub;
    logic o_opcode_x86_ADC_reg_to_reg_mem;
    logic o_opcode_x86_ADC_reg_mem_to_reg;
    logic o_opcode_x86_ADC_imm_to_reg_mem;
    logic o_opcode_x86_ADC_imm_to_acc;
    logic o_opcode_x86_ADD_reg_to_reg_mem;
    logic o_opcode_x86_ADD_reg_mem_to_reg;
    logic o_opcode_x86_ADD_imm_to_reg_mem;
    logic o_opcode_x86_ADD_imm_to_acc;
    logic o_opcode_x86_AND_reg_to_reg_mem;
    logic o_opcode_x86_AND_reg_mem_to_reg;
    logic o_opcode_x86_AND_imm_to_reg_mem;
    logic o_opcode_x86_AND_imm_to_acc;
    logic o_opcode_x86_ARPL_adjust_RPL_field_of_selector;
    logic o_opcode_x86_BOUND_check_array_against_bounds;
    logic o_opcode_x86_BSF_bit_scan_forward;
    logic o_opcode_x86_BSR_bit_scan_reverse;
    logic o_opcode_x86_BSWAP_byte_swap;
    logic o_opcode_x86_BT_reg_mem_with_imm;
    logic o_opcode_x86_BT_reg_mem_with_reg;
    logic o_opcode_x86_BTC_reg_mem_with_imm;
    logic o_opcode_x86_BTC_reg_mem_with_reg;
    logic o_opcode_x86_BTR_reg_mem_with_imm;
    logic o_opcode_x86_BTR_reg_mem_with_reg;
    logic o_opcode_x86_BTS_reg_mem_with_imm;
    logic o_opcode_x86_BTS_reg_mem_with_reg;
    logic o_opcode_x86_CALL_in_same_segment_direct;
    logic o_opcode_x86_CALL_in_same_segment_indirect;
    logic o_opcode_x86_CALL_in_other_segment_direct;
    logic o_opcode_x86_CALL_in_other_segment_indirect;
    logic o_opcode_x86_CBW_convert_byte_to_word;
    logic o_opcode_x86_CDQ_convert_double_word_to_quad_word;
    logic o_opcode_x86_CLC_carry;
    logic o_opcode_x86_CLD_dir;
    logic o_opcode_x86_CLI_int_en;
    logic o_opcode_x86_CLTS_clear_task_switched_flag;
    logic o_opcode_x86_CMC_carry;
    logic o_opcode_x86_CMP_mem_with_reg;
    logic o_opcode_x86_CMP_reg_with_mem;
    logic o_opcode_x86_CMP_imm_with_reg_mem;
    logic o_opcode_x86_CMP_imm_to_acc;
    logic o_opcode_x86_CMPS_compare_string_operands;
    logic o_opcode_x86_CMPXCHG_compare_and_exchange;
    logic o_opcode_x86_CPUID_CPU_identification;
    logic o_opcode_x86_CWD_convert_word_to_double;
    logic o_opcode_x86_CWDE_convert_word_to_double;
    logic o_opcode_x86_DAA_decimal_adjust_AL_after_add;
    logic o_opcode_x86_DAS_decimal_adjust_AL_after_sub;
    logic o_opcode_x86_DEC_reg_mem;
    logic o_opcode_x86_DEC_reg;
    logic o_opcode_x86_DIV_acc_by_reg_mem;
    logic o_opcode_x86_ENTER_enter_procedure;
    logic o_opcode_x86_HLT_halt;
    logic o_opcode_x86_IDIV_acc_by_reg_mem;
    logic o_opcode_x86_IMUL_acc_with_reg_mem;
    logic o_opcode_x86_IMUL_reg_with_reg_mem;
    logic o_opcode_x86_IMUL_reg_mem_with_imm_to_reg;
    logic o_opcode_x86_IN_port_fixed;
    logic o_opcode_x86_IN_port_variable;
    logic o_opcode_x86_INC_reg_mem;
    logic o_opcode_x86_INC_reg;
    logic o_opcode_x86_INS_input_from_DX_port;
    logic o_opcode_str_w;
    logic o_opcode_x86_INT_interrupt_type_n;
    logic o_opcode_x86_INT_interrupt_type_3;
    logic o_opcode_x86_INT_interrupt_type_4;
    logic o_opcode_x86_INVD_invalidate_cache;
    logic o_opcode_x86_INVLPG_invalidate_TLB_entry;
    logic o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size;
    logic o_opcode_x86_IRET_interrupt_return;
    logic o_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp;
    logic o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp;
    logic o_opcode_x86_JCXZ_jump_on_CX_zero;
    logic o_opcode_x86_JMP_to_same_segment_short;
    logic o_opcode_x86_JMP_to_same_segment_direct;
    logic o_opcode_x86_JMP_to_same_segment_indirect;
    logic o_opcode_x86_JMP_to_other_segment_direct;
    logic o_opcode_x86_JMP_to_other_segment_indirect;
    logic o_opcode_x86_LAHF_load_flags_to_ah;
    logic o_opcode_x86_LAR_load_access_rights_byte;
    logic o_opcode_x86_LDS_load_pointer_to_DS;
    logic o_opcode_x86_LEA_load_effective_address_to_reg;
    logic o_opcode_x86_LEAVE_high_level_procedure_exit;
    logic o_opcode_x86_LES_load_pointer_to_ES;
    logic o_opcode_x86_LFS_load_pointer_to_FS;
    logic o_opcode_x86_LGDT_load_global_descriptor_table_reg;
    logic o_opcode_x86_LGS_load_pointer_to_GS;
    logic o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg;
    logic o_opcode_x86_LLDT_load_local_descriptor_table_reg;
    logic o_opcode_x86_LMSW_load_status_word;
    logic o_opcode_x86_LODS_load_string_operand;
    logic o_opcode_x86_LOOP_count;
    logic o_opcode_x86_LOOPZ_count_while_zero;
    logic o_opcode_x86_LOOPNZ_count_while_not_zero;
    logic o_opcode_x86_LSL_load_segment_limit;
    logic o_opcode_x86_LSS_load_pointer_to_SS;
    logic o_opcode_x86_LTR_load_task_register;
    logic o_opcode_x86_MOV_reg_to_reg_mem;
    logic o_opcode_x86_MOV_reg_mem_to_reg;
    logic o_opcode_x86_MOV_imm_to_reg_mem;
    logic o_opcode_x86_MOV_imm_to_reg;
    logic o_opcode_x86_MOV_mem_to_acc;
    logic o_opcode_x86_MOV_acc_to_mem;
    logic o_opcode_x86_MOV_CR_from_reg;
    logic o_opcode_x86_MOV_reg_from_CR;
    logic o_opcode_x86_MOV_DR_from_reg;
    logic o_opcode_x86_MOV_reg_from_DR;
    logic o_opcode_x86_MOV_TR_from_reg;
    logic o_opcode_x86_MOV_reg_from_TR;
    logic o_opcode_x86_MOV_reg_mem_to_sreg;
    logic o_opcode_x86_MOV_sreg_to_reg_mem;
    logic o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg;
    logic o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem;
    logic o_opcode_x86_MOVS_move_data_from_string_to_string;
    logic o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg;
    logic o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg;
    logic o_opcode_x86_MUL_acc_with_reg_mem;
    logic o_opcode_x86_NEG_two_s_complement_negation;
    logic o_opcode_x86_NOP_no_operation;
    logic o_opcode_x86_NOP_no_operation_multi_byte;
    logic o_opcode_x86_NOT_one_s_complement_negation;
    logic o_opcode_x86_OR_reg_to_reg_mem;
    logic o_opcode_x86_OR_reg_mem_to_reg;
    logic o_opcode_x86_OR_imm_to_reg_mem;
    logic o_opcode_x86_OR_imm_to_acc;
    logic o_opcode_x86_OUT_port_fixed;
    logic o_opcode_x86_OUT_port_variable;
    logic o_opcode_x86_OUTS_output_string;
    logic o_opcode_x86_POP_reg_mem;
    logic o_opcode_x86_POP_reg;
    logic o_opcode_x86_POP_sreg_2;
    logic o_opcode_x86_POP_sreg_3;
    logic o_opcode_x86_POPA_popa_gpr;
    logic o_opcode_x86_POPF_popf_flags;
    logic o_opcode_x86_PUSH_reg_mem;
    logic o_opcode_x86_PUSH_reg;
    logic o_opcode_x86_PUSH_sreg_2;
    logic o_opcode_x86_PUSH_sreg_3;
    logic o_opcode_x86_PUSH_imm;
    logic o_opcode_x86_PUSH_pusha_gpr;
    logic o_opcode_x86_PUSHF_pushf_flags;
    logic o_opcode_x86_RCL_reg_mem_by_1;
    logic o_opcode_x86_RCL_reg_mem_by_CL;
    logic o_opcode_x86_RCL_reg_mem_by_imm;
    logic o_opcode_x86_RCR_reg_mem_by_1;
    logic o_opcode_x86_RCR_reg_mem_by_CL;
    logic o_opcode_x86_RCR_reg_mem_by_imm;
    logic o_opcode_x86_RDMSR_read_from_model_specific_reg;
    logic o_opcode_x86_RDPMC_read_performance_monitoring_counters;
    logic o_opcode_x86_RDTSC_read_time_stamp_counter;
    logic o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id;
    logic o_opcode_x86_RET_ret_near;
    logic o_opcode_x86_RET_ret_near_imm;
    logic o_opcode_x86_RET_ret_far;
    logic o_opcode_x86_RET_ret_far_imm;
    logic o_opcode_x86_ROL_reg_mem_by_1;
    logic o_opcode_x86_ROL_reg_mem_by_CL;
    logic o_opcode_x86_ROL_reg_mem_by_imm;
    logic o_opcode_x86_ROR_reg_mem_by_1;
    logic o_opcode_x86_ROR_reg_mem_by_CL;
    logic o_opcode_x86_ROR_reg_mem_by_imm;
    logic o_opcode_x86_RSM_resume_from_system_management_mode;
    logic o_opcode_x86_SAHF_store_ah_to_flags;
    logic o_opcode_x86_SAR_reg_mem_by_1;
    logic o_opcode_x86_SAR_reg_mem_by_CL;
    logic o_opcode_x86_SAR_reg_mem_by_imm;
    logic o_opcode_x86_SBB_reg_to_reg_mem;
    logic o_opcode_x86_SBB_reg_mem_to_reg;
    logic o_opcode_x86_SBB_imm_to_reg_mem;
    logic o_opcode_x86_SBB_imm_to_acc;
    logic o_opcode_x86_SCAS_scan_string;
    logic o_opcode_x86_SETcc_byte_set_on_condition;
    logic o_opcode_x86_SGDT_store_global_descriptor_table_register;
    logic o_opcode_x86_SHL_reg_mem_by_1;
    logic o_opcode_x86_SHL_reg_mem_by_CL;
    logic o_opcode_x86_SHL_reg_mem_by_imm;
    logic o_opcode_x86_SHLD_reg_mem_by_imm;
    logic o_opcode_x86_SHLD_reg_mem_by_CL;
    logic o_opcode_x86_SHR_reg_mem_by_1;
    logic o_opcode_x86_SHR_reg_mem_by_CL;
    logic o_opcode_x86_SHR_reg_mem_by_imm;
    logic o_opcode_x86_SHRD_reg_mem_by_imm;
    logic o_opcode_x86_SHRD_reg_mem_by_CL;
    logic o_opcode_x86_SIDT_store_interrupt_descriptor_table_register;
    logic o_opcode_x86_SLDT_store_local_descriptor_table_register;
    logic o_opcode_x86_SMSW_store_machine_status_word;
    logic o_opcode_x86_STC_carry;
    logic o_opcode_x86_STD_dir;
    logic o_opcode_x86_STI_int_en;
    logic o_opcode_x86_STOS_store_string_data;
    logic o_opcode_x86_STR_store_task_register;
    logic o_opcode_x86_SUB_reg_to_reg_mem;
    logic o_opcode_x86_SUB_reg_mem_to_reg;
    logic o_opcode_x86_SUB_imm_to_reg_mem;
    logic o_opcode_x86_SUB_imm_to_acc;
    logic o_opcode_x86_TEST_reg_mem_and_reg;
    logic o_opcode_x86_TEST_imm_and_reg_mem;
    logic o_opcode_x86_TEST_imm_to_acc;
    logic o_opcode_x86_UD0_undefined_instruction;
    logic o_opcode_x86_UD1_undefined_instruction;
    logic o_opcode_x86_UD2_undefined_instruction;
    logic o_opcode_x86_VERR_verify_a_segment_for_reading;
    logic o_opcode_x86_VERW_verify_a_segment_for_writing;
    logic o_opcode_x86_WAIT_wait;
    logic o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache;
    logic o_opcode_x86_WRMSR_write_to_model_specific_register;
    logic o_opcode_x86_XADD_exchange_and_add;
    logic o_opcode_x86_XCHG_reg_mem_with_reg;
    logic o_opcode_x86_XCHG_reg_with_acc_short;
    logic o_opcode_x86_XLAT_table_look_up_translation;
    logic o_opcode_x86_XOR_reg_to_reg_mem;
    logic o_opcode_x86_XOR_reg_mem_to_reg;
    logic o_opcode_x86_XOR_imm_to_reg_mem;
    logic o_opcode_x86_XOR_imm_to_acc;
    logic o_opcode_x86_CMOVcc_conditional_move;
    logic o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes;
    logic o_opcode_x86_SYSENTER_fast_system_call;
    logic o_opcode_x86_SYSEXIT_fast_system_return;
    logic o_opcode_x86_FXSAVE_save_FPU_SSE_state;
    logic o_opcode_x86_FXRSTOR_restore_FPU_SSE_state;

    dec_x86_opcode u_dut (
        .o_opcode_x86_AAA_ASCII_adjust_after_add                                 (o_opcode_x86_AAA_ASCII_adjust_after_add),
        .o_opcode_x86_AAD_ASCII_AX_before_div                                    (o_opcode_x86_AAD_ASCII_AX_before_div),
        .o_opcode_x86_AAM_ASCII_AX_after_mul                                     (o_opcode_x86_AAM_ASCII_AX_after_mul),
        .o_opcode_x86_AAS_ASCII_adjust_after_sub                                 (o_opcode_x86_AAS_ASCII_adjust_after_sub),
        .o_opcode_x86_ADC_reg_to_reg_mem                                         (o_opcode_x86_ADC_reg_to_reg_mem),
        .o_opcode_x86_ADC_reg_mem_to_reg                                         (o_opcode_x86_ADC_reg_mem_to_reg),
        .o_opcode_x86_ADC_imm_to_reg_mem                                         (o_opcode_x86_ADC_imm_to_reg_mem),
        .o_opcode_x86_ADC_imm_to_acc                                             (o_opcode_x86_ADC_imm_to_acc),
        .o_opcode_x86_ADD_reg_to_reg_mem                                         (o_opcode_x86_ADD_reg_to_reg_mem),
        .o_opcode_x86_ADD_reg_mem_to_reg                                         (o_opcode_x86_ADD_reg_mem_to_reg),
        .o_opcode_x86_ADD_imm_to_reg_mem                                         (o_opcode_x86_ADD_imm_to_reg_mem),
        .o_opcode_x86_ADD_imm_to_acc                                             (o_opcode_x86_ADD_imm_to_acc),
        .o_opcode_x86_AND_reg_to_reg_mem                                         (o_opcode_x86_AND_reg_to_reg_mem),
        .o_opcode_x86_AND_reg_mem_to_reg                                         (o_opcode_x86_AND_reg_mem_to_reg),
        .o_opcode_x86_AND_imm_to_reg_mem                                         (o_opcode_x86_AND_imm_to_reg_mem),
        .o_opcode_x86_AND_imm_to_acc                                             (o_opcode_x86_AND_imm_to_acc),
        .o_opcode_x86_ARPL_adjust_RPL_field_of_selector                          (o_opcode_x86_ARPL_adjust_RPL_field_of_selector),
        .o_opcode_x86_BOUND_check_array_against_bounds                           (o_opcode_x86_BOUND_check_array_against_bounds),
        .o_opcode_x86_BSF_bit_scan_forward                                       (o_opcode_x86_BSF_bit_scan_forward),
        .o_opcode_x86_BSR_bit_scan_reverse                                       (o_opcode_x86_BSR_bit_scan_reverse),
        .o_opcode_x86_BSWAP_byte_swap                                            (o_opcode_x86_BSWAP_byte_swap),
        .o_opcode_x86_BT_reg_mem_with_imm                                        (o_opcode_x86_BT_reg_mem_with_imm),
        .o_opcode_x86_BT_reg_mem_with_reg                                        (o_opcode_x86_BT_reg_mem_with_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm                                       (o_opcode_x86_BTC_reg_mem_with_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg                                       (o_opcode_x86_BTC_reg_mem_with_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm                                       (o_opcode_x86_BTR_reg_mem_with_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg                                       (o_opcode_x86_BTR_reg_mem_with_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm                                       (o_opcode_x86_BTS_reg_mem_with_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg                                       (o_opcode_x86_BTS_reg_mem_with_reg),
        .o_opcode_x86_CALL_in_same_segment_direct                                (o_opcode_x86_CALL_in_same_segment_direct),
        .o_opcode_x86_CALL_in_same_segment_indirect                              (o_opcode_x86_CALL_in_same_segment_indirect),
        .o_opcode_x86_CALL_in_other_segment_direct                               (o_opcode_x86_CALL_in_other_segment_direct),
        .o_opcode_x86_CALL_in_other_segment_indirect                             (o_opcode_x86_CALL_in_other_segment_indirect),
        .o_opcode_x86_CBW_convert_byte_to_word                                   (o_opcode_x86_CBW_convert_byte_to_word),
        .o_opcode_x86_CDQ_convert_double_word_to_quad_word                       (o_opcode_x86_CDQ_convert_double_word_to_quad_word),
        .o_opcode_x86_CLC_carry                                                  (o_opcode_x86_CLC_carry),
        .o_opcode_x86_CLD_dir                                                    (o_opcode_x86_CLD_dir),
        .o_opcode_x86_CLI_int_en                                                 (o_opcode_x86_CLI_int_en),
        .o_opcode_x86_CLTS_clear_task_switched_flag                              (o_opcode_x86_CLTS_clear_task_switched_flag),
        .o_opcode_x86_CMC_carry                                                  (o_opcode_x86_CMC_carry),
        .o_opcode_x86_CMP_mem_with_reg                                           (o_opcode_x86_CMP_mem_with_reg),
        .o_opcode_x86_CMP_reg_with_mem                                           (o_opcode_x86_CMP_reg_with_mem),
        .o_opcode_x86_CMP_imm_with_reg_mem                                       (o_opcode_x86_CMP_imm_with_reg_mem),
        .o_opcode_x86_CMP_imm_to_acc                                             (o_opcode_x86_CMP_imm_to_acc),
        .o_opcode_x86_CMPS_compare_string_operands                               (o_opcode_x86_CMPS_compare_string_operands),
        .o_opcode_x86_CMPXCHG_compare_and_exchange                               (o_opcode_x86_CMPXCHG_compare_and_exchange),
        .o_opcode_x86_CPUID_CPU_identification                                   (o_opcode_x86_CPUID_CPU_identification),
        .o_opcode_x86_CWD_convert_word_to_double                                 (o_opcode_x86_CWD_convert_word_to_double),
        .o_opcode_x86_CWDE_convert_word_to_double                                (o_opcode_x86_CWDE_convert_word_to_double),
        .o_opcode_x86_DAA_decimal_adjust_AL_after_add                            (o_opcode_x86_DAA_decimal_adjust_AL_after_add),
        .o_opcode_x86_DAS_decimal_adjust_AL_after_sub                            (o_opcode_x86_DAS_decimal_adjust_AL_after_sub),
        .o_opcode_x86_DEC_reg_mem                                                (o_opcode_x86_DEC_reg_mem),
        .o_opcode_x86_DEC_reg                                                    (o_opcode_x86_DEC_reg),
        .o_opcode_x86_DIV_acc_by_reg_mem                                         (o_opcode_x86_DIV_acc_by_reg_mem),
        .o_opcode_x86_ENTER_enter_procedure                                      (o_opcode_x86_ENTER_enter_procedure),
        .o_opcode_x86_HLT_halt                                                   (o_opcode_x86_HLT_halt),
        .o_opcode_x86_IDIV_acc_by_reg_mem                                        (o_opcode_x86_IDIV_acc_by_reg_mem),
        .o_opcode_x86_IMUL_acc_with_reg_mem                                      (o_opcode_x86_IMUL_acc_with_reg_mem),
        .o_opcode_x86_IMUL_reg_with_reg_mem                                      (o_opcode_x86_IMUL_reg_with_reg_mem),
        .o_opcode_x86_IMUL_reg_mem_with_imm_to_reg                               (o_opcode_x86_IMUL_reg_mem_with_imm_to_reg),
        .o_opcode_x86_IN_port_fixed                                              (o_opcode_x86_IN_port_fixed),
        .o_opcode_x86_IN_port_variable                                           (o_opcode_x86_IN_port_variable),
        .o_opcode_x86_INC_reg_mem                                                (o_opcode_x86_INC_reg_mem),
        .o_opcode_x86_INC_reg                                                    (o_opcode_x86_INC_reg),
        .o_opcode_x86_INS_input_from_DX_port                                     (o_opcode_x86_INS_input_from_DX_port),
        .o_opcode_str_w                                                          (o_opcode_str_w),
        .o_opcode_x86_INT_interrupt_type_n                                       (o_opcode_x86_INT_interrupt_type_n),
        .o_opcode_x86_INT_interrupt_type_3                                       (o_opcode_x86_INT_interrupt_type_3),
        .o_opcode_x86_INT_interrupt_type_4                                       (o_opcode_x86_INT_interrupt_type_4),
        .o_opcode_x86_INVD_invalidate_cache                                      (o_opcode_x86_INVD_invalidate_cache),
        .o_opcode_x86_INVLPG_invalidate_TLB_entry                                (o_opcode_x86_INVLPG_invalidate_TLB_entry),
        .o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size),
        .o_opcode_x86_IRET_interrupt_return                                      (o_opcode_x86_IRET_interrupt_return),
        .o_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp                         (o_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp),
        .o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp                          (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp),
        .o_opcode_x86_JCXZ_jump_on_CX_zero                                       (o_opcode_x86_JCXZ_jump_on_CX_zero),
        .o_opcode_x86_JMP_to_same_segment_short                                  (o_opcode_x86_JMP_to_same_segment_short),
        .o_opcode_x86_JMP_to_same_segment_direct                                 (o_opcode_x86_JMP_to_same_segment_direct),
        .o_opcode_x86_JMP_to_same_segment_indirect                               (o_opcode_x86_JMP_to_same_segment_indirect),
        .o_opcode_x86_JMP_to_other_segment_direct                                (o_opcode_x86_JMP_to_other_segment_direct),
        .o_opcode_x86_JMP_to_other_segment_indirect                              (o_opcode_x86_JMP_to_other_segment_indirect),
        .o_opcode_x86_LAHF_load_flags_to_ah                                      (o_opcode_x86_LAHF_load_flags_to_ah),
        .o_opcode_x86_LAR_load_access_rights_byte                                (o_opcode_x86_LAR_load_access_rights_byte),
        .o_opcode_x86_LDS_load_pointer_to_DS                                     (o_opcode_x86_LDS_load_pointer_to_DS),
        .o_opcode_x86_LEA_load_effective_address_to_reg                          (o_opcode_x86_LEA_load_effective_address_to_reg),
        .o_opcode_x86_LEAVE_high_level_procedure_exit                            (o_opcode_x86_LEAVE_high_level_procedure_exit),
        .o_opcode_x86_LES_load_pointer_to_ES                                     (o_opcode_x86_LES_load_pointer_to_ES),
        .o_opcode_x86_LFS_load_pointer_to_FS                                     (o_opcode_x86_LFS_load_pointer_to_FS),
        .o_opcode_x86_LGDT_load_global_descriptor_table_reg                      (o_opcode_x86_LGDT_load_global_descriptor_table_reg),
        .o_opcode_x86_LGS_load_pointer_to_GS                                     (o_opcode_x86_LGS_load_pointer_to_GS),
        .o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg                   (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg),
        .o_opcode_x86_LLDT_load_local_descriptor_table_reg                       (o_opcode_x86_LLDT_load_local_descriptor_table_reg),
        .o_opcode_x86_LMSW_load_status_word                                      (o_opcode_x86_LMSW_load_status_word),
        .o_opcode_x86_LODS_load_string_operand                                   (o_opcode_x86_LODS_load_string_operand),
        .o_opcode_x86_LOOP_count                                                 (o_opcode_x86_LOOP_count),
        .o_opcode_x86_LOOPZ_count_while_zero                                     (o_opcode_x86_LOOPZ_count_while_zero),
        .o_opcode_x86_LOOPNZ_count_while_not_zero                                (o_opcode_x86_LOOPNZ_count_while_not_zero),
        .o_opcode_x86_LSL_load_segment_limit                                     (o_opcode_x86_LSL_load_segment_limit),
        .o_opcode_x86_LSS_load_pointer_to_SS                                     (o_opcode_x86_LSS_load_pointer_to_SS),
        .o_opcode_x86_LTR_load_task_register                                     (o_opcode_x86_LTR_load_task_register),
        .o_opcode_x86_MOV_reg_to_reg_mem                                         (o_opcode_x86_MOV_reg_to_reg_mem),
        .o_opcode_x86_MOV_reg_mem_to_reg                                         (o_opcode_x86_MOV_reg_mem_to_reg),
        .o_opcode_x86_MOV_imm_to_reg_mem                                         (o_opcode_x86_MOV_imm_to_reg_mem),
        .o_opcode_x86_MOV_imm_to_reg                                             (o_opcode_x86_MOV_imm_to_reg),
        .o_opcode_x86_MOV_mem_to_acc                                             (o_opcode_x86_MOV_mem_to_acc),
        .o_opcode_x86_MOV_acc_to_mem                                             (o_opcode_x86_MOV_acc_to_mem),
        .o_opcode_x86_MOV_CR_from_reg                                            (o_opcode_x86_MOV_CR_from_reg),
        .o_opcode_x86_MOV_reg_from_CR                                            (o_opcode_x86_MOV_reg_from_CR),
        .o_opcode_x86_MOV_DR_from_reg                                            (o_opcode_x86_MOV_DR_from_reg),
        .o_opcode_x86_MOV_reg_from_DR                                            (o_opcode_x86_MOV_reg_from_DR),
        .o_opcode_x86_MOV_TR_from_reg                                            (o_opcode_x86_MOV_TR_from_reg),
        .o_opcode_x86_MOV_reg_from_TR                                            (o_opcode_x86_MOV_reg_from_TR),
        .o_opcode_x86_MOV_reg_mem_to_sreg                                        (o_opcode_x86_MOV_reg_mem_to_sreg),
        .o_opcode_x86_MOV_sreg_to_reg_mem                                        (o_opcode_x86_MOV_sreg_to_reg_mem),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg        (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem        (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem),
        .o_opcode_x86_MOVS_move_data_from_string_to_string                       (o_opcode_x86_MOVS_move_data_from_string_to_string),
        .o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg                 (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg),
        .o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg                 (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg),
        .o_opcode_x86_MUL_acc_with_reg_mem                                       (o_opcode_x86_MUL_acc_with_reg_mem),
        .o_opcode_x86_NEG_two_s_complement_negation                              (o_opcode_x86_NEG_two_s_complement_negation),
        .o_opcode_x86_NOP_no_operation                                           (o_opcode_x86_NOP_no_operation),
        .o_opcode_x86_NOP_no_operation_multi_byte                                (o_opcode_x86_NOP_no_operation_multi_byte),
        .o_opcode_x86_NOT_one_s_complement_negation                              (o_opcode_x86_NOT_one_s_complement_negation),
        .o_opcode_x86_OR_reg_to_reg_mem                                          (o_opcode_x86_OR_reg_to_reg_mem),
        .o_opcode_x86_OR_reg_mem_to_reg                                          (o_opcode_x86_OR_reg_mem_to_reg),
        .o_opcode_x86_OR_imm_to_reg_mem                                          (o_opcode_x86_OR_imm_to_reg_mem),
        .o_opcode_x86_OR_imm_to_acc                                              (o_opcode_x86_OR_imm_to_acc),
        .o_opcode_x86_OUT_port_fixed                                             (o_opcode_x86_OUT_port_fixed),
        .o_opcode_x86_OUT_port_variable                                          (o_opcode_x86_OUT_port_variable),
        .o_opcode_x86_OUTS_output_string                                         (o_opcode_x86_OUTS_output_string),
        .o_opcode_x86_POP_reg_mem                                                (o_opcode_x86_POP_reg_mem),
        .o_opcode_x86_POP_reg                                                    (o_opcode_x86_POP_reg),
        .o_opcode_x86_POP_sreg_2                                                 (o_opcode_x86_POP_sreg_2),
        .o_opcode_x86_POP_sreg_3                                                 (o_opcode_x86_POP_sreg_3),
        .o_opcode_x86_POPA_popa_gpr                                              (o_opcode_x86_POPA_popa_gpr),
        .o_opcode_x86_POPF_popf_flags                                            (o_opcode_x86_POPF_popf_flags),
        .o_opcode_x86_PUSH_reg_mem                                               (o_opcode_x86_PUSH_reg_mem),
        .o_opcode_x86_PUSH_reg                                                   (o_opcode_x86_PUSH_reg),
        .o_opcode_x86_PUSH_sreg_2                                                (o_opcode_x86_PUSH_sreg_2),
        .o_opcode_x86_PUSH_sreg_3                                                (o_opcode_x86_PUSH_sreg_3),
        .o_opcode_x86_PUSH_imm                                                   (o_opcode_x86_PUSH_imm),
        .o_opcode_x86_PUSH_pusha_gpr                                             (o_opcode_x86_PUSH_pusha_gpr),
        .o_opcode_x86_PUSHF_pushf_flags                                          (o_opcode_x86_PUSHF_pushf_flags),
        .o_opcode_x86_RCL_reg_mem_by_1                                           (o_opcode_x86_RCL_reg_mem_by_1),
        .o_opcode_x86_RCL_reg_mem_by_CL                                          (o_opcode_x86_RCL_reg_mem_by_CL),
        .o_opcode_x86_RCL_reg_mem_by_imm                                         (o_opcode_x86_RCL_reg_mem_by_imm),
        .o_opcode_x86_RCR_reg_mem_by_1                                           (o_opcode_x86_RCR_reg_mem_by_1),
        .o_opcode_x86_RCR_reg_mem_by_CL                                          (o_opcode_x86_RCR_reg_mem_by_CL),
        .o_opcode_x86_RCR_reg_mem_by_imm                                         (o_opcode_x86_RCR_reg_mem_by_imm),
        .o_opcode_x86_RDMSR_read_from_model_specific_reg                         (o_opcode_x86_RDMSR_read_from_model_specific_reg),
        .o_opcode_x86_RDPMC_read_performance_monitoring_counters                 (o_opcode_x86_RDPMC_read_performance_monitoring_counters),
        .o_opcode_x86_RDTSC_read_time_stamp_counter                              (o_opcode_x86_RDTSC_read_time_stamp_counter),
        .o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id             (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id),
        .o_opcode_x86_RET_ret_near                                               (o_opcode_x86_RET_ret_near),
        .o_opcode_x86_RET_ret_near_imm                                           (o_opcode_x86_RET_ret_near_imm),
        .o_opcode_x86_RET_ret_far                                                (o_opcode_x86_RET_ret_far),
        .o_opcode_x86_RET_ret_far_imm                                            (o_opcode_x86_RET_ret_far_imm),
        .o_opcode_x86_ROL_reg_mem_by_1                                           (o_opcode_x86_ROL_reg_mem_by_1),
        .o_opcode_x86_ROL_reg_mem_by_CL                                          (o_opcode_x86_ROL_reg_mem_by_CL),
        .o_opcode_x86_ROL_reg_mem_by_imm                                         (o_opcode_x86_ROL_reg_mem_by_imm),
        .o_opcode_x86_ROR_reg_mem_by_1                                           (o_opcode_x86_ROR_reg_mem_by_1),
        .o_opcode_x86_ROR_reg_mem_by_CL                                          (o_opcode_x86_ROR_reg_mem_by_CL),
        .o_opcode_x86_ROR_reg_mem_by_imm                                         (o_opcode_x86_ROR_reg_mem_by_imm),
        .o_opcode_x86_RSM_resume_from_system_management_mode                     (o_opcode_x86_RSM_resume_from_system_management_mode),
        .o_opcode_x86_SAHF_store_ah_to_flags                                     (o_opcode_x86_SAHF_store_ah_to_flags),
        .o_opcode_x86_SAR_reg_mem_by_1                                           (o_opcode_x86_SAR_reg_mem_by_1),
        .o_opcode_x86_SAR_reg_mem_by_CL                                          (o_opcode_x86_SAR_reg_mem_by_CL),
        .o_opcode_x86_SAR_reg_mem_by_imm                                         (o_opcode_x86_SAR_reg_mem_by_imm),
        .o_opcode_x86_SBB_reg_to_reg_mem                                         (o_opcode_x86_SBB_reg_to_reg_mem),
        .o_opcode_x86_SBB_reg_mem_to_reg                                         (o_opcode_x86_SBB_reg_mem_to_reg),
        .o_opcode_x86_SBB_imm_to_reg_mem                                         (o_opcode_x86_SBB_imm_to_reg_mem),
        .o_opcode_x86_SBB_imm_to_acc                                             (o_opcode_x86_SBB_imm_to_acc),
        .o_opcode_x86_SCAS_scan_string                                           (o_opcode_x86_SCAS_scan_string),
        .o_opcode_x86_SETcc_byte_set_on_condition                                (o_opcode_x86_SETcc_byte_set_on_condition),
        .o_opcode_x86_SGDT_store_global_descriptor_table_register                (o_opcode_x86_SGDT_store_global_descriptor_table_register),
        .o_opcode_x86_SHL_reg_mem_by_1                                           (o_opcode_x86_SHL_reg_mem_by_1),
        .o_opcode_x86_SHL_reg_mem_by_CL                                          (o_opcode_x86_SHL_reg_mem_by_CL),
        .o_opcode_x86_SHL_reg_mem_by_imm                                         (o_opcode_x86_SHL_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_imm                                        (o_opcode_x86_SHLD_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL                                         (o_opcode_x86_SHLD_reg_mem_by_CL),
        .o_opcode_x86_SHR_reg_mem_by_1                                           (o_opcode_x86_SHR_reg_mem_by_1),
        .o_opcode_x86_SHR_reg_mem_by_CL                                          (o_opcode_x86_SHR_reg_mem_by_CL),
        .o_opcode_x86_SHR_reg_mem_by_imm                                         (o_opcode_x86_SHR_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_imm                                        (o_opcode_x86_SHRD_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL                                         (o_opcode_x86_SHRD_reg_mem_by_CL),
        .o_opcode_x86_SIDT_store_interrupt_descriptor_table_register             (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register),
        .o_opcode_x86_SLDT_store_local_descriptor_table_register                 (o_opcode_x86_SLDT_store_local_descriptor_table_register),
        .o_opcode_x86_SMSW_store_machine_status_word                             (o_opcode_x86_SMSW_store_machine_status_word),
        .o_opcode_x86_STC_carry                                                  (o_opcode_x86_STC_carry),
        .o_opcode_x86_STD_dir                                                    (o_opcode_x86_STD_dir),
        .o_opcode_x86_STI_int_en                                                 (o_opcode_x86_STI_int_en),
        .o_opcode_x86_STOS_store_string_data                                     (o_opcode_x86_STOS_store_string_data),
        .o_opcode_x86_STR_store_task_register                                    (o_opcode_x86_STR_store_task_register),
        .o_opcode_x86_SUB_reg_to_reg_mem                                         (o_opcode_x86_SUB_reg_to_reg_mem),
        .o_opcode_x86_SUB_reg_mem_to_reg                                         (o_opcode_x86_SUB_reg_mem_to_reg),
        .o_opcode_x86_SUB_imm_to_reg_mem                                         (o_opcode_x86_SUB_imm_to_reg_mem),
        .o_opcode_x86_SUB_imm_to_acc                                             (o_opcode_x86_SUB_imm_to_acc),
        .o_opcode_x86_TEST_reg_mem_and_reg                                       (o_opcode_x86_TEST_reg_mem_and_reg),
        .o_opcode_x86_TEST_imm_and_reg_mem                                       (o_opcode_x86_TEST_imm_and_reg_mem),
        .o_opcode_x86_TEST_imm_to_acc                                            (o_opcode_x86_TEST_imm_to_acc),
        .o_opcode_x86_UD0_undefined_instruction                                  (o_opcode_x86_UD0_undefined_instruction),
        .o_opcode_x86_UD1_undefined_instruction                                  (o_opcode_x86_UD1_undefined_instruction),
        .o_opcode_x86_UD2_undefined_instruction                                  (o_opcode_x86_UD2_undefined_instruction),
        .o_opcode_x86_VERR_verify_a_segment_for_reading                          (o_opcode_x86_VERR_verify_a_segment_for_reading),
        .o_opcode_x86_VERW_verify_a_segment_for_writing                          (o_opcode_x86_VERW_verify_a_segment_for_writing),
        .o_opcode_x86_WAIT_wait                                                  (o_opcode_x86_WAIT_wait),
        .o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache                 (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache),
        .o_opcode_x86_WRMSR_write_to_model_specific_register                     (o_opcode_x86_WRMSR_write_to_model_specific_register),
        .o_opcode_x86_XADD_exchange_and_add                                      (o_opcode_x86_XADD_exchange_and_add),
        .o_opcode_x86_XCHG_reg_mem_with_reg                                      (o_opcode_x86_XCHG_reg_mem_with_reg),
        .o_opcode_x86_XCHG_reg_with_acc_short                                    (o_opcode_x86_XCHG_reg_with_acc_short),
        .o_opcode_x86_XLAT_table_look_up_translation                             (o_opcode_x86_XLAT_table_look_up_translation),
        .o_opcode_x86_XOR_reg_to_reg_mem                                         (o_opcode_x86_XOR_reg_to_reg_mem),
        .o_opcode_x86_XOR_reg_mem_to_reg                                         (o_opcode_x86_XOR_reg_mem_to_reg),
        .o_opcode_x86_XOR_imm_to_reg_mem                                         (o_opcode_x86_XOR_imm_to_reg_mem),
        .o_opcode_x86_XOR_imm_to_acc                                             (o_opcode_x86_XOR_imm_to_acc),
        .o_opcode_x86_CMOVcc_conditional_move                                    (o_opcode_x86_CMOVcc_conditional_move),
        .o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes                     (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes),
        .o_opcode_x86_SYSENTER_fast_system_call                                  (o_opcode_x86_SYSENTER_fast_system_call),
        .o_opcode_x86_SYSEXIT_fast_system_return                                 (o_opcode_x86_SYSEXIT_fast_system_return),
        .o_opcode_x86_FXSAVE_save_FPU_SSE_state                                  (o_opcode_x86_FXSAVE_save_FPU_SSE_state),
        .o_opcode_x86_FXRSTOR_restore_FPU_SSE_state                              (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state),
        .i_instruction                                                           (i_instruction)
    );

    // Check representative opcode hits including NOP and CMOVcc encodings.
    // Verification objectives:
    //   - Verify key hit flags of top-level x86 opcode decode
    //   - Verify decode of NOP/CMOVcc/CMPXCHG8B/SYSENTER
    // Key checkpoints:
    //   - Each key instruction hits correctly
    //   - The test ends with PASS
    // Test sequence:
    //   - Iterate over int i = 0; i < 4; i++ to apply/check each directed vector or index.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h40.
    //   - Drive i_instruction[2] from 8'hC1.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[2] from 8'hC8.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin

        // For block: Iterate over int i = 0; i < 4; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 4; i++) begin
            i_instruction[i] = 8'h00;
        end
        i_instruction[0] = 8'h90;
        #1;
        if (!o_opcode_x86_NOP_no_operation) begin
            $display("FAIL NOP hit");
            $finish(1);
        end

        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h40;
        i_instruction[2] = 8'hC1;
        #1;
        if (!o_opcode_x86_CMOVcc_conditional_move) begin
            $display("FAIL CMOVcc hit");
            $finish(1);
        end

        i_instruction[1] = 8'hC7;
        i_instruction[2] = 8'hC8;
        #1;
        if (!o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes) begin
            $display("FAIL CMPXCHG8B hit");
            $finish(1);
        end

        i_instruction[1] = 8'h34;
        #1;
        if (!o_opcode_x86_SYSENTER_fast_system_call) begin
            $display("FAIL SYSENTER hit");
            $finish(1);
        end

        $display("PASS dec_x86_opcode_tb");
        $finish;
    end

endmodule
