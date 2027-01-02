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
//  File       : dec_x86_operand_field_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 00:54:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_operand_field, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_operand_field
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
    logic i_opcode_x86_CMOVcc; // conditional_move
    logic i_opcode_ext_2byte;
    logic i_opcode_ext_modrm;
    logic i_opcode_ext_imm8;
    logic i_opcode_x86_AAA; // ASCII_adjust_after_add
    logic i_opcode_x86_AAD; // ASCII_AX_before_div
    logic i_opcode_x86_AAM; // ASCII_AX_after_mul
    logic i_opcode_x86_AAS; // ASCII_adjust_after_sub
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
    logic i_opcode_x86_ARPL; // adjust_RPL_field_of_selector
    logic i_opcode_x86_BOUND; // check_array_against_bounds
    logic i_opcode_x86_BSF; // bit_scan_forward
    logic i_opcode_x86_BSR; // bit_scan_reverse
    logic i_opcode_x86_BSWAP; // byte_swap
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
    logic i_opcode_x86_CBW; // convert_byte_to_word
    logic i_opcode_x86_CDQ; // convert_double_word_to_quad_word
    logic i_opcode_x86_CLC; // carry
    logic i_opcode_x86_CLD; // dir
    logic i_opcode_x86_CLI; // int_en
    logic i_opcode_x86_CLTS; // clear_task_switched_flag
    logic i_opcode_x86_CMC; // carry
    logic i_opcode_x86_CMP_mem_with_reg;
    logic i_opcode_x86_CMP_reg_with_mem;
    logic i_opcode_x86_CMP_imm_with_reg_mem;
    logic i_opcode_x86_CMP; // imm_with_acc
    logic i_opcode_x86_CMPS; // compare_string_operands
    logic i_opcode_x86_CMPXCHG; // compare_and_exchange
    logic i_opcode_x86_CPUID; // CPU_identification
    logic i_opcode_x86_CWD; // convert_word_to_double
    logic i_opcode_x86_CWDE; // convert_word_to_double
    logic i_opcode_x86_DAA; // decimal_adjust_AL_after_add
    logic i_opcode_x86_DAS; // decimal_adjust_AL_after_sub
    logic i_opcode_x86_DEC_reg_mem;
    logic i_opcode_x86_DEC_reg;
    logic i_opcode_x86_DIV_acc_by_reg_mem;
    logic i_opcode_x86_HLT; // halt
    logic i_opcode_x86_IDIV_acc_by_reg_mem;
    logic i_opcode_x86_IMUL_acc_with_reg_mem;
    logic i_opcode_x86_IMUL_reg_with_reg_mem;
    logic i_opcode_x86_IMUL_reg_mem_with_imm_to_reg;
    logic i_opcode_x86_IN_port_fixed;
    logic i_opcode_x86_IN_port_variable;
    logic i_opcode_x86_INC_reg_mem;
    logic i_opcode_x86_INC_reg;
    logic i_opcode_x86_INS; // input_from_DX_port
    logic i_opcode_x86_INT_n; // interrupt_type
    logic i_opcode_x86_INT_3; // interrupt_type
    logic i_opcode_x86_INT_4; // interrupt_type
    logic i_opcode_x86_INVD; // invalidate_cache
    logic i_opcode_x86_INVLPG; // invalidate_TLB_entry
    logic i_opcode_x86_INVPCID; // invalidate_process_ctx_id_without_pfx_operand_size
    logic i_opcode_x86_IRET; // interrupt_return
    logic i_opcode_x86_Jcc_short; // jump_if_cond_is_met
    logic i_opcode_x86_Jcc_near; // jump_if_cond_is_met
    logic i_opcode_x86_JCXZ; // jump_on_CX_zero
    logic i_opcode_x86_JMP_to_same_segment_short;
    logic i_opcode_x86_JMP_to_same_segment_direct;
    logic i_opcode_x86_JMP_to_same_segment_indirect;
    logic i_opcode_x86_JMP_to_other_segment_direct;
    logic i_opcode_x86_JMP_to_other_segment_indirect;
    logic i_opcode_x86_LAHF; // load_flags_to_ah
    logic i_opcode_x86_LAR; // load_access_rights_byte
    logic i_opcode_x86_LDS; // load_pointer_to_DS
    logic i_opcode_x86_LEA; // load_effective_address_to_reg
    logic i_opcode_x86_ENTER; // enter_procedure
    logic i_opcode_x86_LEAVE; // high_level_procedure_exit
    logic i_opcode_x86_LES; // load_pointer_to_ES
    logic i_opcode_x86_LFS; // load_pointer_to_FS
    logic i_opcode_x86_LGDT; // load_global_descriptor_table_reg
    logic i_opcode_x86_LGS; // load_pointer_to_GS
    logic i_opcode_x86_LIDT; // load_interrupt_descriptor_table_reg
    logic i_opcode_x86_LLDT; // load_local_descriptor_table_reg
    logic i_opcode_x86_LMSW; // load_status_word
    logic i_opcode_x86_LODS; // load_string_operand
    logic i_opcode_x86_LOOP; // count
    logic i_opcode_x86_LOOPZ; // count_while_zero
    logic i_opcode_x86_LOOPNZ; // count_while_not_zero
    logic i_opcode_x86_LSL; // load_segment_limit
    logic i_opcode_x86_LSS; // load_pointer_to_SS
    logic i_opcode_x86_LTR; // load_task_register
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
    logic i_opcode_x86_MOVBE_reg_mem_to_reg; // move_data_after_swapping_bytes
    logic i_opcode_x86_MOVBE_reg_to_reg_mem; // move_data_after_swapping_bytes
    logic i_opcode_x86_MOVS; // move_data_from_string_to_string
    logic i_opcode_x86_MOVSX_reg_mem_to_reg; // move_with_sign_extend
    logic i_opcode_x86_MOVZX_reg_mem_to_reg; // move_with_zero_extend
    logic i_opcode_x86_MUL_acc_with_reg_mem;
    logic i_opcode_x86_NEG; // two_s_complement_negation
    logic i_opcode_x86_NOP; // no_operation
    logic i_opcode_x86_NOP_multibyte; // no_operation
    logic i_opcode_x86_NOT; // one_s_complement_negation
    logic i_opcode_x86_OR_reg_to_reg_mem;
    logic i_opcode_x86_OR_reg_mem_to_reg;
    logic i_opcode_x86_OR_imm_to_reg_mem;
    logic i_opcode_x86_OR_imm_to_acc;
    logic i_opcode_x86_OUT_port_fixed;
    logic i_opcode_x86_OUT_port_variable;
    logic i_opcode_x86_OUTS; // output_string
    logic i_opcode_x86_POP_reg_mem;
    logic i_opcode_x86_POP_reg;
    logic i_opcode_x86_POP_sreg_2;
    logic i_opcode_x86_POP_sreg_3;
    logic i_opcode_x86_POPA; // popa_gpr
    logic i_opcode_x86_POPF; // popf_flags
    logic i_opcode_x86_PUSH_reg_mem;
    logic i_opcode_x86_PUSH_reg;
    logic i_opcode_x86_PUSH_sreg_2;
    logic i_opcode_x86_PUSH_sreg_3;
    logic i_opcode_x86_PUSH_imm;
    logic i_opcode_x86_PUSHA; // pusha_gpr
    logic i_opcode_x86_PUSHF; // pushf_flags
    logic i_opcode_x86_RCL_reg_mem_by_1;
    logic i_opcode_x86_RCL_reg_mem_by_CL;
    logic i_opcode_x86_RCL_reg_mem_by_imm;
    logic i_opcode_x86_RCR_reg_mem_by_1;
    logic i_opcode_x86_RCR_reg_mem_by_CL;
    logic i_opcode_x86_RCR_reg_mem_by_imm;
    logic i_opcode_x86_RDMSR; // read_from_model_specific_reg
    logic i_opcode_x86_RDPMC; // read_performance_monitoring_counters
    logic i_opcode_x86_RDTSC; // read_time_stamp_counter
    logic i_opcode_x86_RDTSCP; // read_time_stamp_counter_and_processor_id
    logic i_opcode_x86_RET_near; // ret
    logic i_opcode_x86_RET_near_imm; // ret
    logic i_opcode_x86_RET_far; // ret
    logic i_opcode_x86_RET_far_imm; // ret
    logic i_opcode_x86_ROL_reg_mem_by_1;
    logic i_opcode_x86_ROL_reg_mem_by_CL;
    logic i_opcode_x86_ROL_reg_mem_by_imm;
    logic i_opcode_x86_ROR_reg_mem_by_1;
    logic i_opcode_x86_ROR_reg_mem_by_CL;
    logic i_opcode_x86_ROR_reg_mem_by_imm;
    logic i_opcode_x86_RSM; // resume_from_system_management_mode
    logic i_opcode_x86_SAHF; // store_ah_to_flags
    logic i_opcode_x86_SAR_reg_mem_by_1;
    logic i_opcode_x86_SAR_reg_mem_by_CL;
    logic i_opcode_x86_SAR_reg_mem_by_imm;
    logic i_opcode_x86_SBB_reg_to_reg_mem;
    logic i_opcode_x86_SBB_reg_mem_to_reg;
    logic i_opcode_x86_SBB_imm_to_reg_mem;
    logic i_opcode_x86_SBB_imm_to_acc;
    logic i_opcode_x86_SCAS; // scan_string
    logic i_opcode_x86_SETcc; // byte_set_on_condition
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
    logic i_opcode_x86_SIDT; // store_interrupt_descriptor_table_register
    logic i_opcode_x86_SLDT; // store_local_descriptor_table_register
    logic i_opcode_x86_SMSW; // store_machine_status_word
    logic i_opcode_x86_STC; // set_carry_flag
    logic i_opcode_x86_STD; // set_direction_flag
    logic i_opcode_x86_STI; // set_interrupt_enable_flag
    logic i_opcode_x86_STOS; // store_string_data
    logic i_opcode_x86_STR; // store_task_register
    logic i_opcode_x86_SUB_reg_to_reg_mem;
    logic i_opcode_x86_SUB_reg_mem_to_reg;
    logic i_opcode_x86_SUB_imm_to_reg_mem;
    logic i_opcode_x86_SUB_imm_to_acc;
    logic i_opcode_x86_PUSH_reg_mem_and_reg;
    logic i_opcode_x86_TEST_reg_mem_and_reg;
    logic i_opcode_x86_TEST_imm_and_reg_mem;
    logic i_opcode_x86_TEST; // imm_and_acc
    logic i_opcode_x86_UD0; // undefined_instruction
    logic i_opcode_x86_UD1; // undefined_instruction
    logic i_opcode_x86_UD2; // undefined_instruction
    logic i_opcode_x86_VERR; // verify_a_segment_for_reading
    logic i_opcode_x86_VERW; // verify_a_segment_for_writing
    logic i_opcode_x86_WAIT; // wait
    logic i_opcode_x86_WBINVD; // writeback_and_invalidate_data_cache
    logic i_opcode_x86_WRMSR; // write_to_model_specific_register
    logic i_opcode_x86_XADD; // exchange_and_add
    logic i_opcode_x86_XCHG_reg_mem_with_reg;
    logic i_opcode_x86_XCHG_reg_with_acc_short;
    logic i_opcode_x86_XLAT; // table_look_up_translation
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
        .i_instruction                               (i_instruction),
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
        .o_tttn                                      (o_tttn),
        .o_gpr_reg_index_valid                       (o_gpr_reg_index_valid),
        .o_gpr_reg_index                             (o_gpr_reg_index),
        .o_seg_reg_index_valid                       (o_seg_reg_index_valid),
        .o_seg_reg_index                             (o_seg_reg_index),
        .o_w_valid                                   (o_w_valid),
        .o_w                                         (o_w),
        .o_s_valid                                   (o_s_valid),
        .o_s                                         (o_s),
        .o_eee                                       (o_eee),
        .o_modrm_present                             (o_modrm_present),
        .o_mod                                       (o_mod),
        .o_rm                                        (o_rm),
        .o_imm_size_full                             (o_imm_size_full),
        .o_imm_size_16b                              (o_imm_size_16b),
        .o_imm_size_8b                               (o_imm_size_8b),
        .o_imm_present                               (o_imm_present),
        .o_disp_size_full                            (o_disp_size_full),
        .o_disp_size_8b                              (o_disp_size_8b),
        .o_disp_present                              (o_disp_present),
        .o_opcode_byte_1                             (o_opcode_byte_1),
        .o_opcode_byte_2                             (o_opcode_byte_2),
        .o_opcode_byte_3                             (o_opcode_byte_3),
        .o_decode_error                              (o_decode_error)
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
        i_instruction[0]                            = 8'h00;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
        #1;
        // Vector 1: o_gpr_reg_index_valid
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b1;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b1;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b1;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b1;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b0;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b1;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
        i_instruction[0]                            = 8'h0F;
        i_instruction[1]                            = 8'h00;
        i_instruction[2]                            = 8'h00;
        i_instruction[3]                            = 8'h00;
        i_opcode_x86_CMOVcc                         = 1'b0;
        i_opcode_ext_2byte                          = 1'b1;
        i_opcode_ext_modrm                          = 1'b0;
        i_opcode_ext_imm8                           = 1'b0;
        i_opcode_x86_AAA                            = 1'b0;
        i_opcode_x86_AAD                            = 1'b0;
        i_opcode_x86_AAM                            = 1'b0;
        i_opcode_x86_AAS                            = 1'b0;
        i_opcode_x86_ADC_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADC_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADC_imm_to_acc                 = 1'b0;
        i_opcode_x86_ADD_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_ADD_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_ADD_imm_to_acc                 = 1'b0;
        i_opcode_x86_AND_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_AND_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_AND_imm_to_acc                 = 1'b0;
        i_opcode_x86_ARPL                           = 1'b0;
        i_opcode_x86_BOUND                          = 1'b0;
        i_opcode_x86_BSF                            = 1'b0;
        i_opcode_x86_BSR                            = 1'b0;
        i_opcode_x86_BSWAP                          = 1'b0;
        i_opcode_x86_BT_reg_mem_with_imm            = 1'b0;
        i_opcode_x86_BT_reg_mem_with_reg            = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTC_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTR_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_imm           = 1'b0;
        i_opcode_x86_BTS_reg_mem_with_reg           = 1'b0;
        i_opcode_x86_CALL_in_same_segment_direct    = 1'b0;
        i_opcode_x86_CALL_in_same_segment_indirect  = 1'b0;
        i_opcode_x86_CALL_in_other_segment_direct   = 1'b0;
        i_opcode_x86_CALL_in_other_segment_indirect = 1'b0;
        i_opcode_x86_CBW                            = 1'b0;
        i_opcode_x86_CDQ                            = 1'b0;
        i_opcode_x86_CLC                            = 1'b0;
        i_opcode_x86_CLD                            = 1'b0;
        i_opcode_x86_CLI                            = 1'b0;
        i_opcode_x86_CLTS                           = 1'b0;
        i_opcode_x86_CMC                            = 1'b0;
        i_opcode_x86_CMP_mem_with_reg               = 1'b0;
        i_opcode_x86_CMP_reg_with_mem               = 1'b0;
        i_opcode_x86_CMP_imm_with_reg_mem           = 1'b0;
        i_opcode_x86_CMP                            = 1'b0;
        i_opcode_x86_CMPS                           = 1'b0;
        i_opcode_x86_CMPXCHG                        = 1'b0;
        i_opcode_x86_CPUID                          = 1'b0;
        i_opcode_x86_CWD                            = 1'b0;
        i_opcode_x86_CWDE                           = 1'b0;
        i_opcode_x86_DAA                            = 1'b0;
        i_opcode_x86_DAS                            = 1'b0;
        i_opcode_x86_DEC_reg_mem                    = 1'b0;
        i_opcode_x86_DEC_reg                        = 1'b0;
        i_opcode_x86_DIV_acc_by_reg_mem             = 1'b0;
        i_opcode_x86_HLT                            = 1'b0;
        i_opcode_x86_IDIV_acc_by_reg_mem            = 1'b0;
        i_opcode_x86_IMUL_acc_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_with_reg_mem          = 1'b0;
        i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   = 1'b0;
        i_opcode_x86_IN_port_fixed                  = 1'b0;
        i_opcode_x86_IN_port_variable               = 1'b0;
        i_opcode_x86_INC_reg_mem                    = 1'b0;
        i_opcode_x86_INC_reg                        = 1'b0;
        i_opcode_x86_INS                            = 1'b0;
        i_opcode_x86_INT_n                          = 1'b0;
        i_opcode_x86_INT_3                          = 1'b0;
        i_opcode_x86_INT_4                          = 1'b0;
        i_opcode_x86_INVD                           = 1'b0;
        i_opcode_x86_INVLPG                         = 1'b0;
        i_opcode_x86_INVPCID                        = 1'b0;
        i_opcode_x86_IRET                           = 1'b0;
        i_opcode_x86_Jcc_short                      = 1'b0;
        i_opcode_x86_Jcc_near                       = 1'b0;
        i_opcode_x86_JCXZ                           = 1'b0;
        i_opcode_x86_JMP_to_same_segment_short      = 1'b0;
        i_opcode_x86_JMP_to_same_segment_direct     = 1'b0;
        i_opcode_x86_JMP_to_same_segment_indirect   = 1'b0;
        i_opcode_x86_JMP_to_other_segment_direct    = 1'b0;
        i_opcode_x86_JMP_to_other_segment_indirect  = 1'b0;
        i_opcode_x86_LAHF                           = 1'b0;
        i_opcode_x86_LAR                            = 1'b0;
        i_opcode_x86_LDS                            = 1'b0;
        i_opcode_x86_LEA                            = 1'b0;
        i_opcode_x86_ENTER                          = 1'b0;
        i_opcode_x86_LEAVE                          = 1'b0;
        i_opcode_x86_LES                            = 1'b0;
        i_opcode_x86_LFS                            = 1'b0;
        i_opcode_x86_LGDT                           = 1'b0;
        i_opcode_x86_LGS                            = 1'b0;
        i_opcode_x86_LIDT                           = 1'b0;
        i_opcode_x86_LLDT                           = 1'b0;
        i_opcode_x86_LMSW                           = 1'b0;
        i_opcode_x86_LODS                           = 1'b0;
        i_opcode_x86_LOOP                           = 1'b0;
        i_opcode_x86_LOOPZ                          = 1'b0;
        i_opcode_x86_LOOPNZ                         = 1'b0;
        i_opcode_x86_LSL                            = 1'b0;
        i_opcode_x86_LSS                            = 1'b0;
        i_opcode_x86_LTR                            = 1'b0;
        i_opcode_x86_MOV_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_MOV_imm_to_reg                 = 1'b0;
        i_opcode_x86_MOV_mem_to_acc                 = 1'b0;
        i_opcode_x86_MOV_acc_to_mem                 = 1'b0;
        i_opcode_x86_MOV_CR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_CR                = 1'b0;
        i_opcode_x86_MOV_DR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_DR                = 1'b0;
        i_opcode_x86_MOV_TR_from_reg                = 1'b0;
        i_opcode_x86_MOV_reg_from_TR                = 1'b0;
        i_opcode_x86_MOV_reg_mem_to_sreg            = 1'b0;
        i_opcode_x86_MOV_sreg_to_reg_mem            = 1'b0;
        i_opcode_x86_MOVBE_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVBE_reg_to_reg_mem           = 1'b0;
        i_opcode_x86_MOVS                           = 1'b0;
        i_opcode_x86_MOVSX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MOVZX_reg_mem_to_reg           = 1'b0;
        i_opcode_x86_MUL_acc_with_reg_mem           = 1'b0;
        i_opcode_x86_NEG                            = 1'b0;
        i_opcode_x86_NOP                            = 1'b0;
        i_opcode_x86_NOP_multibyte                  = 1'b0;
        i_opcode_x86_NOT                            = 1'b0;
        i_opcode_x86_OR_reg_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_reg_mem_to_reg              = 1'b0;
        i_opcode_x86_OR_imm_to_reg_mem              = 1'b0;
        i_opcode_x86_OR_imm_to_acc                  = 1'b0;
        i_opcode_x86_OUT_port_fixed                 = 1'b0;
        i_opcode_x86_OUT_port_variable              = 1'b0;
        i_opcode_x86_OUTS                           = 1'b0;
        i_opcode_x86_POP_reg_mem                    = 1'b0;
        i_opcode_x86_POP_reg                        = 1'b0;
        i_opcode_x86_POP_sreg_2                     = 1'b0;
        i_opcode_x86_POP_sreg_3                     = 1'b0;
        i_opcode_x86_POPA                           = 1'b0;
        i_opcode_x86_POPF                           = 1'b0;
        i_opcode_x86_PUSH_reg_mem                   = 1'b0;
        i_opcode_x86_PUSH_reg                       = 1'b0;
        i_opcode_x86_PUSH_sreg_2                    = 1'b0;
        i_opcode_x86_PUSH_sreg_3                    = 1'b0;
        i_opcode_x86_PUSH_imm                       = 1'b0;
        i_opcode_x86_PUSHA                          = 1'b0;
        i_opcode_x86_PUSHF                          = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_RCR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RDMSR                          = 1'b0;
        i_opcode_x86_RDPMC                          = 1'b0;
        i_opcode_x86_RDTSC                          = 1'b0;
        i_opcode_x86_RDTSCP                         = 1'b0;
        i_opcode_x86_RET_near                       = 1'b0;
        i_opcode_x86_RET_near_imm                   = 1'b0;
        i_opcode_x86_RET_far                        = 1'b0;
        i_opcode_x86_RET_far_imm                    = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_ROR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_RSM                            = 1'b0;
        i_opcode_x86_SAHF                           = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SAR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SBB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SBB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SBB_imm_to_acc                 = 1'b0;
        i_opcode_x86_SCAS                           = 1'b0;
        i_opcode_x86_SETcc                          = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHL_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHLD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_1               = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_CL              = 1'b0;
        i_opcode_x86_SHR_reg_mem_by_imm             = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_imm            = 1'b0;
        i_opcode_x86_SHRD_reg_mem_by_CL             = 1'b0;
        i_opcode_x86_SIDT                           = 1'b0;
        i_opcode_x86_SLDT                           = 1'b0;
        i_opcode_x86_SMSW                           = 1'b0;
        i_opcode_x86_STC                            = 1'b0;
        i_opcode_x86_STD                            = 1'b0;
        i_opcode_x86_STI                            = 1'b0;
        i_opcode_x86_STOS                           = 1'b0;
        i_opcode_x86_STR                            = 1'b0;
        i_opcode_x86_SUB_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_SUB_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_SUB_imm_to_acc                 = 1'b0;
        i_opcode_x86_PUSH_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_reg_mem_and_reg           = 1'b0;
        i_opcode_x86_TEST_imm_and_reg_mem           = 1'b0;
        i_opcode_x86_TEST                           = 1'b0;
        i_opcode_x86_UD0                            = 1'b0;
        i_opcode_x86_UD1                            = 1'b0;
        i_opcode_x86_UD2                            = 1'b0;
        i_opcode_x86_VERR                           = 1'b0;
        i_opcode_x86_VERW                           = 1'b0;
        i_opcode_x86_WAIT                           = 1'b0;
        i_opcode_x86_WBINVD                         = 1'b0;
        i_opcode_x86_WRMSR                          = 1'b0;
        i_opcode_x86_XADD                           = 1'b0;
        i_opcode_x86_XCHG_reg_mem_with_reg          = 1'b0;
        i_opcode_x86_XCHG_reg_with_acc_short        = 1'b0;
        i_opcode_x86_XLAT                           = 1'b0;
        i_opcode_x86_XOR_reg_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_reg_mem_to_reg             = 1'b0;
        i_opcode_x86_XOR_imm_to_reg_mem             = 1'b0;
        i_opcode_x86_XOR_imm_to_acc                 = 1'b0;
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
