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
//  File        : dec_x86_operand_field_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_operand_field
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_operand_field, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify operand-field valid bits and field decode
//    - Cover GPR register index, S bit, ModRM presence, 8-bit immediate, and opcode bytes 1/2
//  Test Flow:
//    1. Apply vectors representing different field combinations
//    2. Compare o_gpr_reg_index_valid/o_s_valid/o_modrm_present and other outputs
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected field flags
//    - Opcode byte fields are extracted correctly
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_operand_field_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic i_opcode_x86_CMOVcc_conditional_move;
    logic i_opcode_ext_2byte;
    logic i_opcode_ext_modrm;
    logic i_opcode_ext_imm8;
    logic i_opcode_x86_AAA_ASCII_adjust_after_add;
    logic i_opcode_x86_AAD_ASCII_AX_before_div;
    logic i_opcode_x86_AAM_ASCII_AX_after_mul;
    logic i_opcode_x86_AAS_ASCII_adjust_after_sub;
    logic i_opcode_x86_ADC_reg_to_reg_mem;
    logic i_opcode_x86_ADC_reg_mem_to_reg;
    logic i_opcode_x86_ADC_imm_to_reg_mem;
    logic i_opcode_x86_ADC_imm_to_acc;
    logic i_opcode_x86_ADD_reg_to_reg_mem;
    logic i_opcode_x86_ADD_reg_mem_to_reg;
    logic i_opcode_x86_ADD_imm_to_reg_mem;
    logic i_opcode_x86_ADD_imm_to_acc;
    logic i_opcode_x86_AND_reg_to_reg_mem;
    logic i_opcode_x86_AND_reg_mem_to_reg;
    logic i_opcode_x86_AND_imm_to_reg_mem;
    logic i_opcode_x86_AND_imm_to_acc;
    logic i_opcode_x86_ARPL_adjust_RPL_field_of_selector;
    logic i_opcode_x86_BOUND_check_array_against_bounds;
    logic i_opcode_x86_BSF_bit_scan_forward;
    logic i_opcode_x86_BSR_bit_scan_reverse;
    logic i_opcode_x86_BSWAP_byte_swap;
    logic i_opcode_x86_BT_reg_mem_with_imm;
    logic i_opcode_x86_BT_reg_mem_with_reg;
    logic i_opcode_x86_BTC_reg_mem_with_imm;
    logic i_opcode_x86_BTC_reg_mem_with_reg;
    logic i_opcode_x86_BTR_reg_mem_with_imm;
    logic i_opcode_x86_BTR_reg_mem_with_reg;
    logic i_opcode_x86_BTS_reg_mem_with_imm;
    logic i_opcode_x86_BTS_reg_mem_with_reg;
    logic i_opcode_x86_CALL_in_same_segment_direct;
    logic i_opcode_x86_CALL_in_same_segment_indirect;
    logic i_opcode_x86_CALL_in_other_segment_direct;
    logic i_opcode_x86_CALL_in_other_segment_indirect;
    logic i_opcode_x86_CBW_convert_byte_to_word;
    logic i_opcode_x86_CDQ_convert_double_word_to_quad_word;
    logic i_opcode_x86_CLC_carry;
    logic i_opcode_x86_CLD_dir;
    logic i_opcode_x86_CLI_int_en;
    logic i_opcode_x86_CLTS_clear_task_switched_flag;
    logic i_opcode_x86_CMC_carry;
    logic i_opcode_x86_CMP_mem_with_reg;
    logic i_opcode_x86_CMP_reg_with_mem;
    logic i_opcode_x86_CMP_imm_with_reg_mem;
    logic i_opcode_x86_CMP_imm_with_acc;
    logic i_opcode_x86_CMPS_compare_string_operands;
    logic i_opcode_x86_CMPXCHG_compare_and_exchange;
    logic i_opcode_x86_CPUID_CPU_identification;
    logic i_opcode_x86_CWD_convert_word_to_double;
    logic i_opcode_x86_CWDE_convert_word_to_double;
    logic i_opcode_x86_DAA_decimal_adjust_AL_after_add;
    logic i_opcode_x86_DAS_decimal_adjust_AL_after_sub;
    logic i_opcode_x86_DEC_reg_mem;
    logic i_opcode_x86_DEC_reg;
    logic i_opcode_x86_DIV_acc_by_reg_mem;
    logic i_opcode_x86_HLT_halt;
    logic i_opcode_x86_IDIV_acc_by_reg_mem;
    logic i_opcode_x86_IMUL_acc_with_reg_mem;
    logic i_opcode_x86_IMUL_reg_with_reg_mem;
    logic i_opcode_x86_IMUL_reg_mem_with_imm_to_reg;
    logic i_opcode_x86_IN_port_fixed;
    logic i_opcode_x86_IN_port_variable;
    logic i_opcode_x86_INC_reg_mem;
    logic i_opcode_x86_INC_reg;
    logic i_opcode_x86_INS_input_from_DX_port;
    logic i_opcode_x86_INT_interrupt_type_n;
    logic i_opcode_x86_INT_interrupt_type_3;
    logic i_opcode_x86_INT_interrupt_type_4;
    logic i_opcode_x86_INVD_invalidate_cache;
    logic i_opcode_x86_INVLPG_invalidate_TLB_entry;
    logic i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size;
    logic i_opcode_x86_IRET_interrupt_return;
    logic i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp;
    logic i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp;
    logic i_opcode_x86_JCXZ_jump_on_CX_zero;
    logic i_opcode_x86_JMP_to_same_segment_short;
    logic i_opcode_x86_JMP_to_same_segment_direct;
    logic i_opcode_x86_JMP_to_same_segment_indirect;
    logic i_opcode_x86_JMP_to_other_segment_direct;
    logic i_opcode_x86_JMP_to_other_segment_indirect;
    logic i_opcode_x86_LAHF_load_flags_to_ah;
    logic i_opcode_x86_LAR_load_access_rights_byte;
    logic i_opcode_x86_LDS_load_pointer_to_DS;
    logic i_opcode_x86_LEA_load_effective_address_to_reg;
    logic i_opcode_x86_ENTER_enter_procedure;
    logic i_opcode_x86_LEAVE_high_level_procedure_exit;
    logic i_opcode_x86_LES_load_pointer_to_ES;
    logic i_opcode_x86_LFS_load_pointer_to_FS;
    logic i_opcode_x86_LGDT_load_global_descriptor_table_reg;
    logic i_opcode_x86_LGS_load_pointer_to_GS;
    logic i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg;
    logic i_opcode_x86_LLDT_load_local_descriptor_table_reg;
    logic i_opcode_x86_LMSW_load_status_word;
    logic i_opcode_x86_LODS_load_string_operand;
    logic i_opcode_x86_LOOP_count;
    logic i_opcode_x86_LOOPZ_count_while_zero;
    logic i_opcode_x86_LOOPNZ_count_while_not_zero;
    logic i_opcode_x86_LSL_load_segment_limit;
    logic i_opcode_x86_LSS_load_pointer_to_SS;
    logic i_opcode_x86_LTR_load_task_register;
    logic i_opcode_x86_MOV_reg_to_reg_mem;
    logic i_opcode_x86_MOV_reg_mem_to_reg;
    logic i_opcode_x86_MOV_imm_to_reg_mem;
    logic i_opcode_x86_MOV_imm_to_reg;
    logic i_opcode_x86_MOV_mem_to_acc;
    logic i_opcode_x86_MOV_acc_to_mem;
    logic i_opcode_x86_MOV_CR_from_reg;
    logic i_opcode_x86_MOV_reg_from_CR;
    logic i_opcode_x86_MOV_DR_from_reg;
    logic i_opcode_x86_MOV_reg_from_DR;
    logic i_opcode_x86_MOV_TR_from_reg;
    logic i_opcode_x86_MOV_reg_from_TR;
    logic i_opcode_x86_MOV_reg_mem_to_sreg;
    logic i_opcode_x86_MOV_sreg_to_reg_mem;
    logic i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg;
    logic i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem;
    logic i_opcode_x86_MOVS_move_data_from_string_to_string;
    logic i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg;
    logic i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg;
    logic i_opcode_x86_MUL_acc_with_reg_mem;
    logic i_opcode_x86_NEG_two_s_complement_negation;
    logic i_opcode_x86_NOP_no_operation;
    logic i_opcode_x86_NOP_no_operation_multi_byte;
    logic i_opcode_x86_NOT_one_s_complement_negation;
    logic i_opcode_x86_OR_reg_to_reg_mem;
    logic i_opcode_x86_OR_reg_mem_to_reg;
    logic i_opcode_x86_OR_imm_to_reg_mem;
    logic i_opcode_x86_OR_imm_to_acc;
    logic i_opcode_x86_OUT_port_fixed;
    logic i_opcode_x86_OUT_port_variable;
    logic i_opcode_x86_OUTS_output_string;
    logic i_opcode_x86_POP_reg_mem;
    logic i_opcode_x86_POP_reg;
    logic i_opcode_x86_POP_sreg_2;
    logic i_opcode_x86_POP_sreg_3;
    logic i_opcode_x86_POPA_popa_gpr;
    logic i_opcode_x86_POPF_popf_flags;
    logic i_opcode_x86_PUSH_reg_mem;
    logic i_opcode_x86_PUSH_reg;
    logic i_opcode_x86_PUSH_sreg_2;
    logic i_opcode_x86_PUSH_sreg_3;
    logic i_opcode_x86_PUSH_imm;
    logic i_opcode_x86_PUSH_pusha_gpr;
    logic i_opcode_x86_PUSHF_pushf_flags;
    logic i_opcode_x86_RCL_reg_mem_by_1;
    logic i_opcode_x86_RCL_reg_mem_by_CL;
    logic i_opcode_x86_RCL_reg_mem_by_imm;
    logic i_opcode_x86_RCR_reg_mem_by_1;
    logic i_opcode_x86_RCR_reg_mem_by_CL;
    logic i_opcode_x86_RCR_reg_mem_by_imm;
    logic i_opcode_x86_RDMSR_read_from_model_specific_reg;
    logic i_opcode_x86_RDPMC_read_performance_monitoring_counters;
    logic i_opcode_x86_RDTSC_read_time_stamp_counter;
    logic i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id;
    logic i_opcode_x86_RET_ret_near;
    logic i_opcode_x86_RET_ret_near_imm;
    logic i_opcode_x86_RET_ret_far;
    logic i_opcode_x86_RET_ret_far_imm;
    logic i_opcode_x86_ROL_reg_mem_by_1;
    logic i_opcode_x86_ROL_reg_mem_by_CL;
    logic i_opcode_x86_ROL_reg_mem_by_imm;
    logic i_opcode_x86_ROR_reg_mem_by_1;
    logic i_opcode_x86_ROR_reg_mem_by_CL;
    logic i_opcode_x86_ROR_reg_mem_by_imm;
    logic i_opcode_x86_RSM_resume_from_system_management_mode;
    logic i_opcode_x86_SAHF_store_ah_to_flags;
    logic i_opcode_x86_SAR_reg_mem_by_1;
    logic i_opcode_x86_SAR_reg_mem_by_CL;
    logic i_opcode_x86_SAR_reg_mem_by_imm;
    logic i_opcode_x86_SBB_reg_to_reg_mem;
    logic i_opcode_x86_SBB_reg_mem_to_reg;
    logic i_opcode_x86_SBB_imm_to_reg_mem;
    logic i_opcode_x86_SBB_imm_to_acc;
    logic i_opcode_x86_SCAS_scan_string;
    logic i_opcode_x86_SETcc_byte_set_on_condition;
    logic i_opcode_x86_SHL_reg_mem_by_1;
    logic i_opcode_x86_SHL_reg_mem_by_CL;
    logic i_opcode_x86_SHL_reg_mem_by_imm;
    logic i_opcode_x86_SHLD_reg_mem_by_imm;
    logic i_opcode_x86_SHLD_reg_mem_by_CL;
    logic i_opcode_x86_SHR_reg_mem_by_1;
    logic i_opcode_x86_SHR_reg_mem_by_CL;
    logic i_opcode_x86_SHR_reg_mem_by_imm;
    logic i_opcode_x86_SHRD_reg_mem_by_imm;
    logic i_opcode_x86_SHRD_reg_mem_by_CL;
    logic i_opcode_x86_SIDT_store_interrupt_descriptor_table_register;
    logic i_opcode_x86_SLDT_store_local_descriptor_table_register;
    logic i_opcode_x86_SMSW_store_machine_status_word;
    logic i_opcode_x86_STC_set_carry_flag;
    logic i_opcode_x86_STD_set_direction_flag;
    logic i_opcode_x86_STI_set_interrupt_enable_flag;
    logic i_opcode_x86_STOS_store_string_data;
    logic i_opcode_x86_STR_store_task_register;
    logic i_opcode_x86_SUB_reg_to_reg_mem;
    logic i_opcode_x86_SUB_reg_mem_to_reg;
    logic i_opcode_x86_SUB_imm_to_reg_mem;
    logic i_opcode_x86_SUB_imm_to_acc;
    logic i_opcode_x86_PUSH_reg_mem_and_reg;
    logic i_opcode_x86_TEST_reg_mem_and_reg;
    logic i_opcode_x86_TEST_imm_and_reg_mem;
    logic i_opcode_x86_TEST_imm_and_acc;
    logic i_opcode_x86_UD0_undefined_instruction;
    logic i_opcode_x86_UD1_undefined_instruction;
    logic i_opcode_x86_UD2_undefined_instruction;
    logic i_opcode_x86_VERR_verify_a_segment_for_reading;
    logic i_opcode_x86_VERW_verify_a_segment_for_writing;
    logic i_opcode_x86_WAIT_wait;
    logic i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache;
    logic i_opcode_x86_WRMSR_write_to_model_specific_register;
    logic i_opcode_x86_XADD_exchange_and_add;
    logic i_opcode_x86_XCHG_reg_mem_with_reg;
    logic i_opcode_x86_XCHG_reg_with_acc_short;
    logic i_opcode_x86_XLAT_table_look_up_translation;
    logic i_opcode_x86_XOR_reg_to_reg_mem;
    logic i_opcode_x86_XOR_reg_mem_to_reg;
    logic i_opcode_x86_XOR_imm_to_reg_mem;
    logic i_opcode_x86_XOR_imm_to_acc;
    logic [ 3: 0] o_tttn;
    logic o_gpr_reg_index_valid;
    logic [ 2: 0] o_gpr_reg_index;
    logic o_seg_reg_index_valid;
    logic [ 2: 0] o_seg_reg_index;
    logic o_w_valid;
    logic o_w;
    logic o_s_valid;
    logic o_s;
    logic [ 2: 0] o_eee;
    logic o_modrm_present;
    logic [ 1: 0] o_mod;
    logic [ 2: 0] o_rm;
    logic o_imm_size_full;
    logic o_imm_size_16b;
    logic o_imm_size_8b;
    logic o_imm_present;
    logic o_disp_size_full;
    logic o_disp_size_8b;
    logic o_disp_present;
    logic o_opcode_byte_1;
    logic o_opcode_byte_2;
    logic o_opcode_byte_3;
    logic o_decode_error;

    dec_x86_operand_field u_dut (
        .i_instruction                                                           (i_instruction),
        .i_opcode_x86_CMOVcc_conditional_move                                    (i_opcode_x86_CMOVcc_conditional_move),
        .i_opcode_ext_2byte                                                      (i_opcode_ext_2byte),
        .i_opcode_ext_modrm                                                      (i_opcode_ext_modrm),
        .i_opcode_ext_imm8                                                       (i_opcode_ext_imm8),
        .i_opcode_x86_AAA_ASCII_adjust_after_add                                 (i_opcode_x86_AAA_ASCII_adjust_after_add),
        .i_opcode_x86_AAD_ASCII_AX_before_div                                    (i_opcode_x86_AAD_ASCII_AX_before_div),
        .i_opcode_x86_AAM_ASCII_AX_after_mul                                     (i_opcode_x86_AAM_ASCII_AX_after_mul),
        .i_opcode_x86_AAS_ASCII_adjust_after_sub                                 (i_opcode_x86_AAS_ASCII_adjust_after_sub),
        .i_opcode_x86_ADC_reg_to_reg_mem                                         (i_opcode_x86_ADC_reg_to_reg_mem),
        .i_opcode_x86_ADC_reg_mem_to_reg                                         (i_opcode_x86_ADC_reg_mem_to_reg),
        .i_opcode_x86_ADC_imm_to_reg_mem                                         (i_opcode_x86_ADC_imm_to_reg_mem),
        .i_opcode_x86_ADC_imm_to_acc                                             (i_opcode_x86_ADC_imm_to_acc),
        .i_opcode_x86_ADD_reg_to_reg_mem                                         (i_opcode_x86_ADD_reg_to_reg_mem),
        .i_opcode_x86_ADD_reg_mem_to_reg                                         (i_opcode_x86_ADD_reg_mem_to_reg),
        .i_opcode_x86_ADD_imm_to_reg_mem                                         (i_opcode_x86_ADD_imm_to_reg_mem),
        .i_opcode_x86_ADD_imm_to_acc                                             (i_opcode_x86_ADD_imm_to_acc),
        .i_opcode_x86_AND_reg_to_reg_mem                                         (i_opcode_x86_AND_reg_to_reg_mem),
        .i_opcode_x86_AND_reg_mem_to_reg                                         (i_opcode_x86_AND_reg_mem_to_reg),
        .i_opcode_x86_AND_imm_to_reg_mem                                         (i_opcode_x86_AND_imm_to_reg_mem),
        .i_opcode_x86_AND_imm_to_acc                                             (i_opcode_x86_AND_imm_to_acc),
        .i_opcode_x86_ARPL_adjust_RPL_field_of_selector                          (i_opcode_x86_ARPL_adjust_RPL_field_of_selector),
        .i_opcode_x86_BOUND_check_array_against_bounds                           (i_opcode_x86_BOUND_check_array_against_bounds),
        .i_opcode_x86_BSF_bit_scan_forward                                       (i_opcode_x86_BSF_bit_scan_forward),
        .i_opcode_x86_BSR_bit_scan_reverse                                       (i_opcode_x86_BSR_bit_scan_reverse),
        .i_opcode_x86_BSWAP_byte_swap                                            (i_opcode_x86_BSWAP_byte_swap),
        .i_opcode_x86_BT_reg_mem_with_imm                                        (i_opcode_x86_BT_reg_mem_with_imm),
        .i_opcode_x86_BT_reg_mem_with_reg                                        (i_opcode_x86_BT_reg_mem_with_reg),
        .i_opcode_x86_BTC_reg_mem_with_imm                                       (i_opcode_x86_BTC_reg_mem_with_imm),
        .i_opcode_x86_BTC_reg_mem_with_reg                                       (i_opcode_x86_BTC_reg_mem_with_reg),
        .i_opcode_x86_BTR_reg_mem_with_imm                                       (i_opcode_x86_BTR_reg_mem_with_imm),
        .i_opcode_x86_BTR_reg_mem_with_reg                                       (i_opcode_x86_BTR_reg_mem_with_reg),
        .i_opcode_x86_BTS_reg_mem_with_imm                                       (i_opcode_x86_BTS_reg_mem_with_imm),
        .i_opcode_x86_BTS_reg_mem_with_reg                                       (i_opcode_x86_BTS_reg_mem_with_reg),
        .i_opcode_x86_CALL_in_same_segment_direct                                (i_opcode_x86_CALL_in_same_segment_direct),
        .i_opcode_x86_CALL_in_same_segment_indirect                              (i_opcode_x86_CALL_in_same_segment_indirect),
        .i_opcode_x86_CALL_in_other_segment_direct                               (i_opcode_x86_CALL_in_other_segment_direct),
        .i_opcode_x86_CALL_in_other_segment_indirect                             (i_opcode_x86_CALL_in_other_segment_indirect),
        .i_opcode_x86_CBW_convert_byte_to_word                                   (i_opcode_x86_CBW_convert_byte_to_word),
        .i_opcode_x86_CDQ_convert_double_word_to_quad_word                       (i_opcode_x86_CDQ_convert_double_word_to_quad_word),
        .i_opcode_x86_CLC_carry                                                  (i_opcode_x86_CLC_carry),
        .i_opcode_x86_CLD_dir                                                    (i_opcode_x86_CLD_dir),
        .i_opcode_x86_CLI_int_en                                                 (i_opcode_x86_CLI_int_en),
        .i_opcode_x86_CLTS_clear_task_switched_flag                              (i_opcode_x86_CLTS_clear_task_switched_flag),
        .i_opcode_x86_CMC_carry                                                  (i_opcode_x86_CMC_carry),
        .i_opcode_x86_CMP_mem_with_reg                                           (i_opcode_x86_CMP_mem_with_reg),
        .i_opcode_x86_CMP_reg_with_mem                                           (i_opcode_x86_CMP_reg_with_mem),
        .i_opcode_x86_CMP_imm_with_reg_mem                                       (i_opcode_x86_CMP_imm_with_reg_mem),
        .i_opcode_x86_CMP_imm_with_acc                                           (i_opcode_x86_CMP_imm_with_acc),
        .i_opcode_x86_CMPS_compare_string_operands                               (i_opcode_x86_CMPS_compare_string_operands),
        .i_opcode_x86_CMPXCHG_compare_and_exchange                               (i_opcode_x86_CMPXCHG_compare_and_exchange),
        .i_opcode_x86_CPUID_CPU_identification                                   (i_opcode_x86_CPUID_CPU_identification),
        .i_opcode_x86_CWD_convert_word_to_double                                 (i_opcode_x86_CWD_convert_word_to_double),
        .i_opcode_x86_CWDE_convert_word_to_double                                (i_opcode_x86_CWDE_convert_word_to_double),
        .i_opcode_x86_DAA_decimal_adjust_AL_after_add                            (i_opcode_x86_DAA_decimal_adjust_AL_after_add),
        .i_opcode_x86_DAS_decimal_adjust_AL_after_sub                            (i_opcode_x86_DAS_decimal_adjust_AL_after_sub),
        .i_opcode_x86_DEC_reg_mem                                                (i_opcode_x86_DEC_reg_mem),
        .i_opcode_x86_DEC_reg                                                    (i_opcode_x86_DEC_reg),
        .i_opcode_x86_DIV_acc_by_reg_mem                                         (i_opcode_x86_DIV_acc_by_reg_mem),
        .i_opcode_x86_HLT_halt                                                   (i_opcode_x86_HLT_halt),
        .i_opcode_x86_IDIV_acc_by_reg_mem                                        (i_opcode_x86_IDIV_acc_by_reg_mem),
        .i_opcode_x86_IMUL_acc_with_reg_mem                                      (i_opcode_x86_IMUL_acc_with_reg_mem),
        .i_opcode_x86_IMUL_reg_with_reg_mem                                      (i_opcode_x86_IMUL_reg_with_reg_mem),
        .i_opcode_x86_IMUL_reg_mem_with_imm_to_reg                               (i_opcode_x86_IMUL_reg_mem_with_imm_to_reg),
        .i_opcode_x86_IN_port_fixed                                              (i_opcode_x86_IN_port_fixed),
        .i_opcode_x86_IN_port_variable                                           (i_opcode_x86_IN_port_variable),
        .i_opcode_x86_INC_reg_mem                                                (i_opcode_x86_INC_reg_mem),
        .i_opcode_x86_INC_reg                                                    (i_opcode_x86_INC_reg),
        .i_opcode_x86_INS_input_from_DX_port                                     (i_opcode_x86_INS_input_from_DX_port),
        .i_opcode_x86_INT_interrupt_type_n                                       (i_opcode_x86_INT_interrupt_type_n),
        .i_opcode_x86_INT_interrupt_type_3                                       (i_opcode_x86_INT_interrupt_type_3),
        .i_opcode_x86_INT_interrupt_type_4                                       (i_opcode_x86_INT_interrupt_type_4),
        .i_opcode_x86_INVD_invalidate_cache                                      (i_opcode_x86_INVD_invalidate_cache),
        .i_opcode_x86_INVLPG_invalidate_TLB_entry                                (i_opcode_x86_INVLPG_invalidate_TLB_entry),
        .i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size (i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size),
        .i_opcode_x86_IRET_interrupt_return                                      (i_opcode_x86_IRET_interrupt_return),
        .i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp                         (i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp),
        .i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp                          (i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp),
        .i_opcode_x86_JCXZ_jump_on_CX_zero                                       (i_opcode_x86_JCXZ_jump_on_CX_zero),
        .i_opcode_x86_JMP_to_same_segment_short                                  (i_opcode_x86_JMP_to_same_segment_short),
        .i_opcode_x86_JMP_to_same_segment_direct                                 (i_opcode_x86_JMP_to_same_segment_direct),
        .i_opcode_x86_JMP_to_same_segment_indirect                               (i_opcode_x86_JMP_to_same_segment_indirect),
        .i_opcode_x86_JMP_to_other_segment_direct                                (i_opcode_x86_JMP_to_other_segment_direct),
        .i_opcode_x86_JMP_to_other_segment_indirect                              (i_opcode_x86_JMP_to_other_segment_indirect),
        .i_opcode_x86_LAHF_load_flags_to_ah                                      (i_opcode_x86_LAHF_load_flags_to_ah),
        .i_opcode_x86_LAR_load_access_rights_byte                                (i_opcode_x86_LAR_load_access_rights_byte),
        .i_opcode_x86_LDS_load_pointer_to_DS                                     (i_opcode_x86_LDS_load_pointer_to_DS),
        .i_opcode_x86_LEA_load_effective_address_to_reg                          (i_opcode_x86_LEA_load_effective_address_to_reg),
        .i_opcode_x86_ENTER_enter_procedure                                      (i_opcode_x86_ENTER_enter_procedure),
        .i_opcode_x86_LEAVE_high_level_procedure_exit                            (i_opcode_x86_LEAVE_high_level_procedure_exit),
        .i_opcode_x86_LES_load_pointer_to_ES                                     (i_opcode_x86_LES_load_pointer_to_ES),
        .i_opcode_x86_LFS_load_pointer_to_FS                                     (i_opcode_x86_LFS_load_pointer_to_FS),
        .i_opcode_x86_LGDT_load_global_descriptor_table_reg                      (i_opcode_x86_LGDT_load_global_descriptor_table_reg),
        .i_opcode_x86_LGS_load_pointer_to_GS                                     (i_opcode_x86_LGS_load_pointer_to_GS),
        .i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg                   (i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg),
        .i_opcode_x86_LLDT_load_local_descriptor_table_reg                       (i_opcode_x86_LLDT_load_local_descriptor_table_reg),
        .i_opcode_x86_LMSW_load_status_word                                      (i_opcode_x86_LMSW_load_status_word),
        .i_opcode_x86_LODS_load_string_operand                                   (i_opcode_x86_LODS_load_string_operand),
        .i_opcode_x86_LOOP_count                                                 (i_opcode_x86_LOOP_count),
        .i_opcode_x86_LOOPZ_count_while_zero                                     (i_opcode_x86_LOOPZ_count_while_zero),
        .i_opcode_x86_LOOPNZ_count_while_not_zero                                (i_opcode_x86_LOOPNZ_count_while_not_zero),
        .i_opcode_x86_LSL_load_segment_limit                                     (i_opcode_x86_LSL_load_segment_limit),
        .i_opcode_x86_LSS_load_pointer_to_SS                                     (i_opcode_x86_LSS_load_pointer_to_SS),
        .i_opcode_x86_LTR_load_task_register                                     (i_opcode_x86_LTR_load_task_register),
        .i_opcode_x86_MOV_reg_to_reg_mem                                         (i_opcode_x86_MOV_reg_to_reg_mem),
        .i_opcode_x86_MOV_reg_mem_to_reg                                         (i_opcode_x86_MOV_reg_mem_to_reg),
        .i_opcode_x86_MOV_imm_to_reg_mem                                         (i_opcode_x86_MOV_imm_to_reg_mem),
        .i_opcode_x86_MOV_imm_to_reg                                             (i_opcode_x86_MOV_imm_to_reg),
        .i_opcode_x86_MOV_mem_to_acc                                             (i_opcode_x86_MOV_mem_to_acc),
        .i_opcode_x86_MOV_acc_to_mem                                             (i_opcode_x86_MOV_acc_to_mem),
        .i_opcode_x86_MOV_CR_from_reg                                            (i_opcode_x86_MOV_CR_from_reg),
        .i_opcode_x86_MOV_reg_from_CR                                            (i_opcode_x86_MOV_reg_from_CR),
        .i_opcode_x86_MOV_DR_from_reg                                            (i_opcode_x86_MOV_DR_from_reg),
        .i_opcode_x86_MOV_reg_from_DR                                            (i_opcode_x86_MOV_reg_from_DR),
        .i_opcode_x86_MOV_TR_from_reg                                            (i_opcode_x86_MOV_TR_from_reg),
        .i_opcode_x86_MOV_reg_from_TR                                            (i_opcode_x86_MOV_reg_from_TR),
        .i_opcode_x86_MOV_reg_mem_to_sreg                                        (i_opcode_x86_MOV_reg_mem_to_sreg),
        .i_opcode_x86_MOV_sreg_to_reg_mem                                        (i_opcode_x86_MOV_sreg_to_reg_mem),
        .i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg        (i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg),
        .i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem        (i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem),
        .i_opcode_x86_MOVS_move_data_from_string_to_string                       (i_opcode_x86_MOVS_move_data_from_string_to_string),
        .i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg                 (i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg),
        .i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg                 (i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg),
        .i_opcode_x86_MUL_acc_with_reg_mem                                       (i_opcode_x86_MUL_acc_with_reg_mem),
        .i_opcode_x86_NEG_two_s_complement_negation                              (i_opcode_x86_NEG_two_s_complement_negation),
        .i_opcode_x86_NOP_no_operation                                           (i_opcode_x86_NOP_no_operation),
        .i_opcode_x86_NOP_no_operation_multi_byte                                (i_opcode_x86_NOP_no_operation_multi_byte),
        .i_opcode_x86_NOT_one_s_complement_negation                              (i_opcode_x86_NOT_one_s_complement_negation),
        .i_opcode_x86_OR_reg_to_reg_mem                                          (i_opcode_x86_OR_reg_to_reg_mem),
        .i_opcode_x86_OR_reg_mem_to_reg                                          (i_opcode_x86_OR_reg_mem_to_reg),
        .i_opcode_x86_OR_imm_to_reg_mem                                          (i_opcode_x86_OR_imm_to_reg_mem),
        .i_opcode_x86_OR_imm_to_acc                                              (i_opcode_x86_OR_imm_to_acc),
        .i_opcode_x86_OUT_port_fixed                                             (i_opcode_x86_OUT_port_fixed),
        .i_opcode_x86_OUT_port_variable                                          (i_opcode_x86_OUT_port_variable),
        .i_opcode_x86_OUTS_output_string                                         (i_opcode_x86_OUTS_output_string),
        .i_opcode_x86_POP_reg_mem                                                (i_opcode_x86_POP_reg_mem),
        .i_opcode_x86_POP_reg                                                    (i_opcode_x86_POP_reg),
        .i_opcode_x86_POP_sreg_2                                                 (i_opcode_x86_POP_sreg_2),
        .i_opcode_x86_POP_sreg_3                                                 (i_opcode_x86_POP_sreg_3),
        .i_opcode_x86_POPA_popa_gpr                                              (i_opcode_x86_POPA_popa_gpr),
        .i_opcode_x86_POPF_popf_flags                                            (i_opcode_x86_POPF_popf_flags),
        .i_opcode_x86_PUSH_reg_mem                                               (i_opcode_x86_PUSH_reg_mem),
        .i_opcode_x86_PUSH_reg                                                   (i_opcode_x86_PUSH_reg),
        .i_opcode_x86_PUSH_sreg_2                                                (i_opcode_x86_PUSH_sreg_2),
        .i_opcode_x86_PUSH_sreg_3                                                (i_opcode_x86_PUSH_sreg_3),
        .i_opcode_x86_PUSH_imm                                                   (i_opcode_x86_PUSH_imm),
        .i_opcode_x86_PUSH_pusha_gpr                                             (i_opcode_x86_PUSH_pusha_gpr),
        .i_opcode_x86_PUSHF_pushf_flags                                          (i_opcode_x86_PUSHF_pushf_flags),
        .i_opcode_x86_RCL_reg_mem_by_1                                           (i_opcode_x86_RCL_reg_mem_by_1),
        .i_opcode_x86_RCL_reg_mem_by_CL                                          (i_opcode_x86_RCL_reg_mem_by_CL),
        .i_opcode_x86_RCL_reg_mem_by_imm                                         (i_opcode_x86_RCL_reg_mem_by_imm),
        .i_opcode_x86_RCR_reg_mem_by_1                                           (i_opcode_x86_RCR_reg_mem_by_1),
        .i_opcode_x86_RCR_reg_mem_by_CL                                          (i_opcode_x86_RCR_reg_mem_by_CL),
        .i_opcode_x86_RCR_reg_mem_by_imm                                         (i_opcode_x86_RCR_reg_mem_by_imm),
        .i_opcode_x86_RDMSR_read_from_model_specific_reg                         (i_opcode_x86_RDMSR_read_from_model_specific_reg),
        .i_opcode_x86_RDPMC_read_performance_monitoring_counters                 (i_opcode_x86_RDPMC_read_performance_monitoring_counters),
        .i_opcode_x86_RDTSC_read_time_stamp_counter                              (i_opcode_x86_RDTSC_read_time_stamp_counter),
        .i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id             (i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id),
        .i_opcode_x86_RET_ret_near                                               (i_opcode_x86_RET_ret_near),
        .i_opcode_x86_RET_ret_near_imm                                           (i_opcode_x86_RET_ret_near_imm),
        .i_opcode_x86_RET_ret_far                                                (i_opcode_x86_RET_ret_far),
        .i_opcode_x86_RET_ret_far_imm                                            (i_opcode_x86_RET_ret_far_imm),
        .i_opcode_x86_ROL_reg_mem_by_1                                           (i_opcode_x86_ROL_reg_mem_by_1),
        .i_opcode_x86_ROL_reg_mem_by_CL                                          (i_opcode_x86_ROL_reg_mem_by_CL),
        .i_opcode_x86_ROL_reg_mem_by_imm                                         (i_opcode_x86_ROL_reg_mem_by_imm),
        .i_opcode_x86_ROR_reg_mem_by_1                                           (i_opcode_x86_ROR_reg_mem_by_1),
        .i_opcode_x86_ROR_reg_mem_by_CL                                          (i_opcode_x86_ROR_reg_mem_by_CL),
        .i_opcode_x86_ROR_reg_mem_by_imm                                         (i_opcode_x86_ROR_reg_mem_by_imm),
        .i_opcode_x86_RSM_resume_from_system_management_mode                     (i_opcode_x86_RSM_resume_from_system_management_mode),
        .i_opcode_x86_SAHF_store_ah_to_flags                                     (i_opcode_x86_SAHF_store_ah_to_flags),
        .i_opcode_x86_SAR_reg_mem_by_1                                           (i_opcode_x86_SAR_reg_mem_by_1),
        .i_opcode_x86_SAR_reg_mem_by_CL                                          (i_opcode_x86_SAR_reg_mem_by_CL),
        .i_opcode_x86_SAR_reg_mem_by_imm                                         (i_opcode_x86_SAR_reg_mem_by_imm),
        .i_opcode_x86_SBB_reg_to_reg_mem                                         (i_opcode_x86_SBB_reg_to_reg_mem),
        .i_opcode_x86_SBB_reg_mem_to_reg                                         (i_opcode_x86_SBB_reg_mem_to_reg),
        .i_opcode_x86_SBB_imm_to_reg_mem                                         (i_opcode_x86_SBB_imm_to_reg_mem),
        .i_opcode_x86_SBB_imm_to_acc                                             (i_opcode_x86_SBB_imm_to_acc),
        .i_opcode_x86_SCAS_scan_string                                           (i_opcode_x86_SCAS_scan_string),
        .i_opcode_x86_SETcc_byte_set_on_condition                                (i_opcode_x86_SETcc_byte_set_on_condition),
        .i_opcode_x86_SHL_reg_mem_by_1                                           (i_opcode_x86_SHL_reg_mem_by_1),
        .i_opcode_x86_SHL_reg_mem_by_CL                                          (i_opcode_x86_SHL_reg_mem_by_CL),
        .i_opcode_x86_SHL_reg_mem_by_imm                                         (i_opcode_x86_SHL_reg_mem_by_imm),
        .i_opcode_x86_SHLD_reg_mem_by_imm                                        (i_opcode_x86_SHLD_reg_mem_by_imm),
        .i_opcode_x86_SHLD_reg_mem_by_CL                                         (i_opcode_x86_SHLD_reg_mem_by_CL),
        .i_opcode_x86_SHR_reg_mem_by_1                                           (i_opcode_x86_SHR_reg_mem_by_1),
        .i_opcode_x86_SHR_reg_mem_by_CL                                          (i_opcode_x86_SHR_reg_mem_by_CL),
        .i_opcode_x86_SHR_reg_mem_by_imm                                         (i_opcode_x86_SHR_reg_mem_by_imm),
        .i_opcode_x86_SHRD_reg_mem_by_imm                                        (i_opcode_x86_SHRD_reg_mem_by_imm),
        .i_opcode_x86_SHRD_reg_mem_by_CL                                         (i_opcode_x86_SHRD_reg_mem_by_CL),
        .i_opcode_x86_SIDT_store_interrupt_descriptor_table_register             (i_opcode_x86_SIDT_store_interrupt_descriptor_table_register),
        .i_opcode_x86_SLDT_store_local_descriptor_table_register                 (i_opcode_x86_SLDT_store_local_descriptor_table_register),
        .i_opcode_x86_SMSW_store_machine_status_word                             (i_opcode_x86_SMSW_store_machine_status_word),
        .i_opcode_x86_STC_set_carry_flag                                         (i_opcode_x86_STC_set_carry_flag),
        .i_opcode_x86_STD_set_direction_flag                                     (i_opcode_x86_STD_set_direction_flag),
        .i_opcode_x86_STI_set_interrupt_enable_flag                              (i_opcode_x86_STI_set_interrupt_enable_flag),
        .i_opcode_x86_STOS_store_string_data                                     (i_opcode_x86_STOS_store_string_data),
        .i_opcode_x86_STR_store_task_register                                    (i_opcode_x86_STR_store_task_register),
        .i_opcode_x86_SUB_reg_to_reg_mem                                         (i_opcode_x86_SUB_reg_to_reg_mem),
        .i_opcode_x86_SUB_reg_mem_to_reg                                         (i_opcode_x86_SUB_reg_mem_to_reg),
        .i_opcode_x86_SUB_imm_to_reg_mem                                         (i_opcode_x86_SUB_imm_to_reg_mem),
        .i_opcode_x86_SUB_imm_to_acc                                             (i_opcode_x86_SUB_imm_to_acc),
        .i_opcode_x86_PUSH_reg_mem_and_reg                                       (i_opcode_x86_PUSH_reg_mem_and_reg),
        .i_opcode_x86_TEST_reg_mem_and_reg                                       (i_opcode_x86_TEST_reg_mem_and_reg),
        .i_opcode_x86_TEST_imm_and_reg_mem                                       (i_opcode_x86_TEST_imm_and_reg_mem),
        .i_opcode_x86_TEST_imm_and_acc                                           (i_opcode_x86_TEST_imm_and_acc),
        .i_opcode_x86_UD0_undefined_instruction                                  (i_opcode_x86_UD0_undefined_instruction),
        .i_opcode_x86_UD1_undefined_instruction                                  (i_opcode_x86_UD1_undefined_instruction),
        .i_opcode_x86_UD2_undefined_instruction                                  (i_opcode_x86_UD2_undefined_instruction),
        .i_opcode_x86_VERR_verify_a_segment_for_reading                          (i_opcode_x86_VERR_verify_a_segment_for_reading),
        .i_opcode_x86_VERW_verify_a_segment_for_writing                          (i_opcode_x86_VERW_verify_a_segment_for_writing),
        .i_opcode_x86_WAIT_wait                                                  (i_opcode_x86_WAIT_wait),
        .i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache                 (i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache),
        .i_opcode_x86_WRMSR_write_to_model_specific_register                     (i_opcode_x86_WRMSR_write_to_model_specific_register),
        .i_opcode_x86_XADD_exchange_and_add                                      (i_opcode_x86_XADD_exchange_and_add),
        .i_opcode_x86_XCHG_reg_mem_with_reg                                      (i_opcode_x86_XCHG_reg_mem_with_reg),
        .i_opcode_x86_XCHG_reg_with_acc_short                                    (i_opcode_x86_XCHG_reg_with_acc_short),
        .i_opcode_x86_XLAT_table_look_up_translation                             (i_opcode_x86_XLAT_table_look_up_translation),
        .i_opcode_x86_XOR_reg_to_reg_mem                                         (i_opcode_x86_XOR_reg_to_reg_mem),
        .i_opcode_x86_XOR_reg_mem_to_reg                                         (i_opcode_x86_XOR_reg_mem_to_reg),
        .i_opcode_x86_XOR_imm_to_reg_mem                                         (i_opcode_x86_XOR_imm_to_reg_mem),
        .i_opcode_x86_XOR_imm_to_acc                                             (i_opcode_x86_XOR_imm_to_acc),
        .o_tttn                                                                  (o_tttn),
        .o_gpr_reg_index_valid                                                   (o_gpr_reg_index_valid),
        .o_gpr_reg_index                                                         (o_gpr_reg_index),
        .o_seg_reg_index_valid                                                   (o_seg_reg_index_valid),
        .o_seg_reg_index                                                         (o_seg_reg_index),
        .o_w_valid                                                               (o_w_valid),
        .o_w                                                                     (o_w),
        .o_s_valid                                                               (o_s_valid),
        .o_s                                                                     (o_s),
        .o_eee                                                                   (o_eee),
        .o_modrm_present                                                         (o_modrm_present),
        .o_mod                                                                   (o_mod),
        .o_rm                                                                    (o_rm),
        .o_imm_size_full                                                         (o_imm_size_full),
        .o_imm_size_16b                                                          (o_imm_size_16b),
        .o_imm_size_8b                                                           (o_imm_size_8b),
        .o_imm_present                                                           (o_imm_present),
        .o_disp_size_full                                                        (o_disp_size_full),
        .o_disp_size_8b                                                          (o_disp_size_8b),
        .o_disp_present                                                          (o_disp_present),
        .o_opcode_byte_1                                                         (o_opcode_byte_1),
        .o_opcode_byte_2                                                         (o_opcode_byte_2),
        .o_opcode_byte_3                                                         (o_opcode_byte_3),
        .o_decode_error                                                          (o_decode_error)
    );

    // Exhaustively apply opcode combinations and verify decoded operand fields.
    // Verification objectives:
    //   - Verify operand-field valid bits and field decode
    //   - Cover GPR register index, S bit, ModRM presence, 8-bit immediate, and opcode bytes 1/2
    // Key checkpoints:
    //   - Each vector hits the expected field flags
    //   - Opcode byte fields are extracted correctly
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Drive the stimulus/control signals i_opcode_x86_CMOVcc_conditional_move, i_opcode_ext_2byte, i_opcode_ext_modrm, i_opcode_ext_imm8, i_opcode_x86_AAA_ASCII_adjust_after_add, i_opcode_x86_AAD_ASCII_AX_before_div, i_opcode_x86_AAM_ASCII_AX_after_mul, i_opcode_x86_AAS_ASCII_adjust_after_sub, i_opcode_x86_ADC_reg_to_reg_mem, i_opcode_x86_ADC_reg_mem_to_reg, i_opcode_x86_ADC_imm_to_reg_mem, i_opcode_x86_ADC_imm_to_acc, i_opcode_x86_ADD_reg_to_reg_mem, i_opcode_x86_ADD_reg_mem_to_reg, i_opcode_x86_ADD_imm_to_reg_mem, i_opcode_x86_ADD_imm_to_acc, i_opcode_x86_AND_reg_to_reg_mem, i_opcode_x86_AND_reg_mem_to_reg, i_opcode_x86_AND_imm_to_reg_mem, i_opcode_x86_AND_imm_to_acc, i_opcode_x86_ARPL_adjust_RPL_field_of_selector, i_opcode_x86_BOUND_check_array_against_bounds, i_opcode_x86_BSF_bit_scan_forward, i_opcode_x86_BSR_bit_scan_reverse, i_opcode_x86_BSWAP_byte_swap, i_opcode_x86_BT_reg_mem_with_imm, i_opcode_x86_BT_reg_mem_with_reg, i_opcode_x86_BTC_reg_mem_with_imm, i_opcode_x86_BTC_reg_mem_with_reg, i_opcode_x86_BTR_reg_mem_with_imm, i_opcode_x86_BTR_reg_mem_with_reg, i_opcode_x86_BTS_reg_mem_with_imm, i_opcode_x86_BTS_reg_mem_with_reg, i_opcode_x86_CALL_in_same_segment_direct, i_opcode_x86_CALL_in_same_segment_indirect, i_opcode_x86_CALL_in_other_segment_direct, i_opcode_x86_CALL_in_other_segment_indirect, i_opcode_x86_CBW_convert_byte_to_word, i_opcode_x86_CDQ_convert_double_word_to_quad_word, i_opcode_x86_CLC_carry, i_opcode_x86_CLD_dir, i_opcode_x86_CLI_int_en, i_opcode_x86_CLTS_clear_task_switched_flag, i_opcode_x86_CMC_carry, i_opcode_x86_CMP_mem_with_reg, i_opcode_x86_CMP_reg_with_mem, i_opcode_x86_CMP_imm_with_reg_mem, i_opcode_x86_CMP_imm_with_acc, i_opcode_x86_CMPS_compare_string_operands, i_opcode_x86_CMPXCHG_compare_and_exchange, i_opcode_x86_CPUID_CPU_identification, i_opcode_x86_CWD_convert_word_to_double, i_opcode_x86_CWDE_convert_word_to_double, i_opcode_x86_DAA_decimal_adjust_AL_after_add, i_opcode_x86_DAS_decimal_adjust_AL_after_sub, i_opcode_x86_DEC_reg_mem, i_opcode_x86_DEC_reg, i_opcode_x86_DIV_acc_by_reg_mem, i_opcode_x86_HLT_halt, i_opcode_x86_IDIV_acc_by_reg_mem, i_opcode_x86_IMUL_acc_with_reg_mem, i_opcode_x86_IMUL_reg_with_reg_mem, i_opcode_x86_IMUL_reg_mem_with_imm_to_reg, i_opcode_x86_IN_port_fixed, i_opcode_x86_IN_port_variable, i_opcode_x86_INC_reg_mem, i_opcode_x86_INC_reg, i_opcode_x86_INS_input_from_DX_port, i_opcode_x86_INT_interrupt_type_n, i_opcode_x86_INT_interrupt_type_3, i_opcode_x86_INT_interrupt_type_4, i_opcode_x86_INVD_invalidate_cache, i_opcode_x86_INVLPG_invalidate_TLB_entry, i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size, i_opcode_x86_IRET_interrupt_return, i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp, i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp, i_opcode_x86_JCXZ_jump_on_CX_zero, i_opcode_x86_JMP_to_same_segment_short, i_opcode_x86_JMP_to_same_segment_direct, i_opcode_x86_JMP_to_same_segment_indirect, i_opcode_x86_JMP_to_other_segment_direct, i_opcode_x86_JMP_to_other_segment_indirect, i_opcode_x86_LAHF_load_flags_to_ah, i_opcode_x86_LAR_load_access_rights_byte, i_opcode_x86_LDS_load_pointer_to_DS, i_opcode_x86_LEA_load_effective_address_to_reg, i_opcode_x86_ENTER_enter_procedure, i_opcode_x86_LEAVE_high_level_procedure_exit, i_opcode_x86_LES_load_pointer_to_ES, i_opcode_x86_LFS_load_pointer_to_FS, i_opcode_x86_LGDT_load_global_descriptor_table_reg, i_opcode_x86_LGS_load_pointer_to_GS, i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg, i_opcode_x86_LLDT_load_local_descriptor_table_reg, i_opcode_x86_LMSW_load_status_word, i_opcode_x86_LODS_load_string_operand, i_opcode_x86_LOOP_count, i_opcode_x86_LOOPZ_count_while_zero, i_opcode_x86_LOOPNZ_count_while_not_zero, i_opcode_x86_LSL_load_segment_limit, i_opcode_x86_LSS_load_pointer_to_SS, i_opcode_x86_LTR_load_task_register, i_opcode_x86_MOV_reg_to_reg_mem, i_opcode_x86_MOV_reg_mem_to_reg, i_opcode_x86_MOV_imm_to_reg_mem, i_opcode_x86_MOV_imm_to_reg, i_opcode_x86_MOV_mem_to_acc, i_opcode_x86_MOV_acc_to_mem, i_opcode_x86_MOV_CR_from_reg, i_opcode_x86_MOV_reg_from_CR, i_opcode_x86_MOV_DR_from_reg, i_opcode_x86_MOV_reg_from_DR, i_opcode_x86_MOV_TR_from_reg, i_opcode_x86_MOV_reg_from_TR, i_opcode_x86_MOV_reg_mem_to_sreg, i_opcode_x86_MOV_sreg_to_reg_mem, i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg, i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem, i_opcode_x86_MOVS_move_data_from_string_to_string, i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg, i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg, i_opcode_x86_MUL_acc_with_reg_mem, i_opcode_x86_NEG_two_s_complement_negation, i_opcode_x86_NOP_no_operation, i_opcode_x86_NOP_no_operation_multi_byte, i_opcode_x86_NOT_one_s_complement_negation, i_opcode_x86_OR_reg_to_reg_mem, i_opcode_x86_OR_reg_mem_to_reg, i_opcode_x86_OR_imm_to_reg_mem, i_opcode_x86_OR_imm_to_acc, i_opcode_x86_OUT_port_fixed, i_opcode_x86_OUT_port_variable, i_opcode_x86_OUTS_output_string, i_opcode_x86_POP_reg_mem, i_opcode_x86_POP_reg, i_opcode_x86_POP_sreg_2, i_opcode_x86_POP_sreg_3, i_opcode_x86_POPA_popa_gpr, i_opcode_x86_POPF_popf_flags, i_opcode_x86_PUSH_reg_mem, i_opcode_x86_PUSH_reg, i_opcode_x86_PUSH_sreg_2, i_opcode_x86_PUSH_sreg_3, i_opcode_x86_PUSH_imm, i_opcode_x86_PUSH_pusha_gpr, i_opcode_x86_PUSHF_pushf_flags, i_opcode_x86_RCL_reg_mem_by_1, i_opcode_x86_RCL_reg_mem_by_CL, i_opcode_x86_RCL_reg_mem_by_imm, i_opcode_x86_RCR_reg_mem_by_1, i_opcode_x86_RCR_reg_mem_by_CL, i_opcode_x86_RCR_reg_mem_by_imm, i_opcode_x86_RDMSR_read_from_model_specific_reg, i_opcode_x86_RDPMC_read_performance_monitoring_counters, i_opcode_x86_RDTSC_read_time_stamp_counter, i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id, i_opcode_x86_RET_ret_near, i_opcode_x86_RET_ret_near_imm, i_opcode_x86_RET_ret_far, i_opcode_x86_RET_ret_far_imm, i_opcode_x86_ROL_reg_mem_by_1, i_opcode_x86_ROL_reg_mem_by_CL, i_opcode_x86_ROL_reg_mem_by_imm, i_opcode_x86_ROR_reg_mem_by_1, i_opcode_x86_ROR_reg_mem_by_CL, i_opcode_x86_ROR_reg_mem_by_imm, i_opcode_x86_RSM_resume_from_system_management_mode, i_opcode_x86_SAHF_store_ah_to_flags, i_opcode_x86_SAR_reg_mem_by_1, i_opcode_x86_SAR_reg_mem_by_CL, i_opcode_x86_SAR_reg_mem_by_imm, i_opcode_x86_SBB_reg_to_reg_mem, i_opcode_x86_SBB_reg_mem_to_reg, i_opcode_x86_SBB_imm_to_reg_mem, i_opcode_x86_SBB_imm_to_acc, i_opcode_x86_SCAS_scan_string, i_opcode_x86_SETcc_byte_set_on_condition, i_opcode_x86_SHL_reg_mem_by_1, i_opcode_x86_SHL_reg_mem_by_CL, i_opcode_x86_SHL_reg_mem_by_imm, i_opcode_x86_SHLD_reg_mem_by_imm, i_opcode_x86_SHLD_reg_mem_by_CL, i_opcode_x86_SHR_reg_mem_by_1, i_opcode_x86_SHR_reg_mem_by_CL, i_opcode_x86_SHR_reg_mem_by_imm, i_opcode_x86_SHRD_reg_mem_by_imm, i_opcode_x86_SHRD_reg_mem_by_CL, i_opcode_x86_SIDT_store_interrupt_descriptor_table_register, i_opcode_x86_SLDT_store_local_descriptor_table_register, i_opcode_x86_SMSW_store_machine_status_word, i_opcode_x86_STC_set_carry_flag, i_opcode_x86_STD_set_direction_flag, i_opcode_x86_STI_set_interrupt_enable_flag, i_opcode_x86_STOS_store_string_data, i_opcode_x86_STR_store_task_register, i_opcode_x86_SUB_reg_to_reg_mem, i_opcode_x86_SUB_reg_mem_to_reg, i_opcode_x86_SUB_imm_to_reg_mem, i_opcode_x86_SUB_imm_to_acc, i_opcode_x86_PUSH_reg_mem_and_reg, i_opcode_x86_TEST_reg_mem_and_reg, i_opcode_x86_TEST_imm_and_reg_mem, i_opcode_x86_TEST_imm_and_acc, i_opcode_x86_UD0_undefined_instruction, i_opcode_x86_UD1_undefined_instruction, i_opcode_x86_UD2_undefined_instruction, i_opcode_x86_VERR_verify_a_segment_for_reading, i_opcode_x86_VERW_verify_a_segment_for_writing, i_opcode_x86_WAIT_wait, i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache, i_opcode_x86_WRMSR_write_to_model_specific_register, i_opcode_x86_XADD_exchange_and_add, i_opcode_x86_XCHG_reg_mem_with_reg, i_opcode_x86_XCHG_reg_with_acc_short, i_opcode_x86_XLAT_table_look_up_translation, i_opcode_x86_XOR_reg_to_reg_mem, i_opcode_x86_XOR_reg_mem_to_reg, i_opcode_x86_XOR_imm_to_reg_mem, i_opcode_x86_XOR_imm_to_acc to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        // Vector 1: o_gpr_reg_index_valid
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b1;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b1) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b1) ||
            (o_s_valid !== 1'b0) ||
            (o_modrm_present !== 1'b1) ||
            (o_imm_size_full !== 1'b0) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b0) ||
            (o_imm_present !== 1'b0) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b1) ||
            (o_opcode_byte_2 !== 1'b0) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 1 (o_gpr_reg_index_valid)");
            $finish(1);
        end
        // Vector 2: o_s_valid
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b1;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b0) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b1) ||
            (o_s_valid !== 1'b1) ||
            (o_modrm_present !== 1'b1) ||
            (o_imm_size_full !== 1'b1) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b0) ||
            (o_imm_present !== 1'b1) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b1) ||
            (o_opcode_byte_2 !== 1'b0) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 2 (o_s_valid)");
            $finish(1);
        end
        // Vector 3: o_modrm_present
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b1;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b0) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b0) ||
            (o_s_valid !== 1'b0) ||
            (o_modrm_present !== 1'b1) ||
            (o_imm_size_full !== 1'b0) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b0) ||
            (o_imm_present !== 1'b0) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b1) ||
            (o_opcode_byte_2 !== 1'b0) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 3 (o_modrm_present)");
            $finish(1);
        end
        // Vector 4: o_imm_size_8b
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b1;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b0) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b0) ||
            (o_s_valid !== 1'b0) ||
            (o_modrm_present !== 1'b0) ||
            (o_imm_size_full !== 1'b0) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b1) ||
            (o_imm_present !== 1'b1) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b0) ||
            (o_opcode_byte_2 !== 1'b0) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 4 (o_imm_size_8b)");
            $finish(1);
        end
        // Vector 5: o_opcode_byte_1
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b0;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b1;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b0) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b0) ||
            (o_s_valid !== 1'b0) ||
            (o_modrm_present !== 1'b0) ||
            (o_imm_size_full !== 1'b0) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b0) ||
            (o_imm_present !== 1'b0) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b1) ||
            (o_opcode_byte_2 !== 1'b0) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 5 (o_opcode_byte_1)");
            $finish(1);
        end
        // Vector 6: o_opcode_byte_2
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        i_opcode_x86_CMOVcc_conditional_move = 1'b0;
        i_opcode_ext_2byte = 1'b1;
        i_opcode_ext_modrm = 1'b0;
        i_opcode_ext_imm8 = 1'b0;
        i_opcode_x86_AAA_ASCII_adjust_after_add = 1'b0;
        i_opcode_x86_AAD_ASCII_AX_before_div = 1'b0;
        i_opcode_x86_AAM_ASCII_AX_after_mul = 1'b0;
        i_opcode_x86_AAS_ASCII_adjust_after_sub = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADC_imm_to_acc = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem = 1'b0;
        i_opcode_x86_ADD_imm_to_acc = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem = 1'b0;
        i_opcode_x86_AND_imm_to_acc = 1'b0;
        i_opcode_x86_ARPL_adjust_RPL_field_of_selector = 1'b0;
        i_opcode_x86_BOUND_check_array_against_bounds = 1'b0;
        i_opcode_x86_BSF_bit_scan_forward = 1'b0;
        i_opcode_x86_BSR_bit_scan_reverse = 1'b0;
        i_opcode_x86_BSWAP_byte_swap = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW_convert_byte_to_word = 1'b0;
        i_opcode_x86_CDQ_convert_double_word_to_quad_word = 1'b0;
        i_opcode_x86_CLC_carry = 1'b0;
        i_opcode_x86_CLD_dir = 1'b0;
        i_opcode_x86_CLI_int_en = 1'b0;
        i_opcode_x86_CLTS_clear_task_switched_flag = 1'b0;
        i_opcode_x86_CMC_carry = 1'b0;
        i_opcode_x86_CMP_mem_with_reg = 1'b0;
        i_opcode_x86_CMP_reg_with_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem = 1'b0;
        i_opcode_x86_CMP_imm_with_acc = 1'b0;
        i_opcode_x86_CMPS_compare_string_operands = 1'b0;
        i_opcode_x86_CMPXCHG_compare_and_exchange = 1'b0;
        i_opcode_x86_CPUID_CPU_identification = 1'b0;
        i_opcode_x86_CWD_convert_word_to_double = 1'b0;
        i_opcode_x86_CWDE_convert_word_to_double = 1'b0;
        i_opcode_x86_DAA_decimal_adjust_AL_after_add = 1'b0;
        i_opcode_x86_DAS_decimal_adjust_AL_after_sub = 1'b0;
        i_opcode_x86_DEC_reg_mem = 1'b0;
        i_opcode_x86_DEC_reg = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_HLT_halt = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg = 1'b0;
        i_opcode_x86_IN_port_fixed = 1'b0;
        i_opcode_x86_IN_port_variable = 1'b0;
        i_opcode_x86_INC_reg_mem = 1'b0;
        i_opcode_x86_INC_reg = 1'b0;
        i_opcode_x86_INS_input_from_DX_port = 1'b0;
        i_opcode_x86_INT_interrupt_type_n = 1'b0;
        i_opcode_x86_INT_interrupt_type_3 = 1'b0;
        i_opcode_x86_INT_interrupt_type_4 = 1'b0;
        i_opcode_x86_INVD_invalidate_cache = 1'b0;
        i_opcode_x86_INVLPG_invalidate_TLB_entry = 1'b0;
        i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size = 1'b0;
        i_opcode_x86_IRET_interrupt_return = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp = 1'b0;
        i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp = 1'b0;
        i_opcode_x86_JCXZ_jump_on_CX_zero = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect = 1'b0;
        i_opcode_x86_LAHF_load_flags_to_ah = 1'b0;
        i_opcode_x86_LAR_load_access_rights_byte = 1'b0;
        i_opcode_x86_LDS_load_pointer_to_DS = 1'b0;
        i_opcode_x86_LEA_load_effective_address_to_reg = 1'b0;
        i_opcode_x86_ENTER_enter_procedure = 1'b0;
        i_opcode_x86_LEAVE_high_level_procedure_exit = 1'b0;
        i_opcode_x86_LES_load_pointer_to_ES = 1'b0;
        i_opcode_x86_LFS_load_pointer_to_FS = 1'b0;
        i_opcode_x86_LGDT_load_global_descriptor_table_reg = 1'b0;
        i_opcode_x86_LGS_load_pointer_to_GS = 1'b0;
        i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg = 1'b0;
        i_opcode_x86_LLDT_load_local_descriptor_table_reg = 1'b0;
        i_opcode_x86_LMSW_load_status_word = 1'b0;
        i_opcode_x86_LODS_load_string_operand = 1'b0;
        i_opcode_x86_LOOP_count = 1'b0;
        i_opcode_x86_LOOPZ_count_while_zero = 1'b0;
        i_opcode_x86_LOOPNZ_count_while_not_zero = 1'b0;
        i_opcode_x86_LSL_load_segment_limit = 1'b0;
        i_opcode_x86_LSS_load_pointer_to_SS = 1'b0;
        i_opcode_x86_LTR_load_task_register = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem = 1'b0;
        i_opcode_x86_MOV_imm_to_reg = 1'b0;
        i_opcode_x86_MOV_mem_to_acc = 1'b0;
        i_opcode_x86_MOV_acc_to_mem = 1'b0;
        i_opcode_x86_MOV_CR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_CR = 1'b0;
        i_opcode_x86_MOV_DR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_DR = 1'b0;
        i_opcode_x86_MOV_TR_from_reg = 1'b0;
        i_opcode_x86_MOV_reg_from_TR = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg = 1'b0;
        i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem = 1'b0;
        i_opcode_x86_MOVS_move_data_from_string_to_string = 1'b0;
        i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem = 1'b0;
        i_opcode_x86_NEG_two_s_complement_negation = 1'b0;
        i_opcode_x86_NOP_no_operation = 1'b0;
        i_opcode_x86_NOP_no_operation_multi_byte = 1'b0;
        i_opcode_x86_NOT_one_s_complement_negation = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_OR_imm_to_acc = 1'b0;
        i_opcode_x86_OUT_port_fixed = 1'b0;
        i_opcode_x86_OUT_port_variable = 1'b0;
        i_opcode_x86_OUTS_output_string = 1'b0;
        i_opcode_x86_POP_reg_mem = 1'b0;
        i_opcode_x86_POP_reg = 1'b0;
        i_opcode_x86_POP_sreg_2 = 1'b0;
        i_opcode_x86_POP_sreg_3 = 1'b0;
        i_opcode_x86_POPA_popa_gpr = 1'b0;
        i_opcode_x86_POPF_popf_flags = 1'b0;
        i_opcode_x86_PUSH_reg_mem = 1'b0;
        i_opcode_x86_PUSH_reg = 1'b0;
        i_opcode_x86_PUSH_sreg_2 = 1'b0;
        i_opcode_x86_PUSH_sreg_3 = 1'b0;
        i_opcode_x86_PUSH_imm = 1'b0;
        i_opcode_x86_PUSH_pusha_gpr = 1'b0;
        i_opcode_x86_PUSHF_pushf_flags = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RDMSR_read_from_model_specific_reg = 1'b0;
        i_opcode_x86_RDPMC_read_performance_monitoring_counters = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter = 1'b0;
        i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id = 1'b0;
        i_opcode_x86_RET_ret_near = 1'b0;
        i_opcode_x86_RET_ret_near_imm = 1'b0;
        i_opcode_x86_RET_ret_far = 1'b0;
        i_opcode_x86_RET_ret_far_imm = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_RSM_resume_from_system_management_mode = 1'b0;
        i_opcode_x86_SAHF_store_ah_to_flags = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SBB_imm_to_acc = 1'b0;
        i_opcode_x86_SCAS_scan_string = 1'b0;
        i_opcode_x86_SETcc_byte_set_on_condition = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1 = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL = 1'b0;
        i_opcode_x86_SIDT_store_interrupt_descriptor_table_register = 1'b0;
        i_opcode_x86_SLDT_store_local_descriptor_table_register = 1'b0;
        i_opcode_x86_SMSW_store_machine_status_word = 1'b0;
        i_opcode_x86_STC_set_carry_flag = 1'b0;
        i_opcode_x86_STD_set_direction_flag = 1'b0;
        i_opcode_x86_STI_set_interrupt_enable_flag = 1'b0;
        i_opcode_x86_STOS_store_string_data = 1'b0;
        i_opcode_x86_STR_store_task_register = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem = 1'b0;
        i_opcode_x86_SUB_imm_to_acc = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem = 1'b0;
        i_opcode_x86_TEST_imm_and_acc = 1'b0;
        i_opcode_x86_UD0_undefined_instruction = 1'b0;
        i_opcode_x86_UD1_undefined_instruction = 1'b0;
        i_opcode_x86_UD2_undefined_instruction = 1'b0;
        i_opcode_x86_VERR_verify_a_segment_for_reading = 1'b0;
        i_opcode_x86_VERW_verify_a_segment_for_writing = 1'b0;
        i_opcode_x86_WAIT_wait = 1'b0;
        i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache = 1'b0;
        i_opcode_x86_WRMSR_write_to_model_specific_register = 1'b0;
        i_opcode_x86_XADD_exchange_and_add = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short = 1'b0;
        i_opcode_x86_XLAT_table_look_up_translation = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem = 1'b0;
        i_opcode_x86_XOR_imm_to_acc = 1'b0;
        #1;
        if (
            (o_gpr_reg_index_valid !== 1'b0) ||
            (o_seg_reg_index_valid !== 1'b0) ||
            (o_w_valid !== 1'b0) ||
            (o_s_valid !== 1'b0) ||
            (o_modrm_present !== 1'b0) ||
            (o_imm_size_full !== 1'b0) ||
            (o_imm_size_16b !== 1'b0) ||
            (o_imm_size_8b !== 1'b0) ||
            (o_imm_present !== 1'b0) ||
            (o_disp_size_full !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_present !== 1'b0) ||
            (o_opcode_byte_1 !== 1'b0) ||
            (o_opcode_byte_2 !== 1'b1) ||
            (o_opcode_byte_3 !== 1'b0) ||
            (o_decode_error !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_field vector 6 (o_opcode_byte_2)");
            $finish(1);
        end
        $display("PASS dec_x86_operand_field_tb");
        $finish;
    end

endmodule
