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
//  File       : dec_x86_opcode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 00:54:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_opcode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_opcode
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
    logic o_opcode_x86_AAA; // ASCII_adjust_after_add
    logic o_opcode_x86_AAD; // ASCII_AX_before_div
    logic o_opcode_x86_AAM; // ASCII_AX_after_mul
    logic o_opcode_x86_AAS; // ASCII_adjust_after_sub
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
    logic o_opcode_x86_ARPL; // adjust_RPL_field_of_selector
    logic o_opcode_x86_BOUND; // check_array_against_bounds
    logic o_opcode_x86_BSF; // bit_scan_forward
    logic o_opcode_x86_BSR; // bit_scan_reverse
    logic o_opcode_x86_BSWAP; // byte_swap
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
    logic o_opcode_x86_CBW; // convert_byte_to_word
    logic o_opcode_x86_CDQ; // convert_double_word_to_quad_word
    logic o_opcode_x86_CLC; // carry
    logic o_opcode_x86_CLD; // dir
    logic o_opcode_x86_CLI; // int_en
    logic o_opcode_x86_CLTS; // clear_task_switched_flag
    logic o_opcode_x86_CMC; // carry
    logic o_opcode_x86_CMP_mem_with_reg;
    logic o_opcode_x86_CMP_reg_with_mem;
    logic o_opcode_x86_CMP_imm_with_reg_mem;
    logic o_opcode_x86_CMP_imm_to_acc;
    logic o_opcode_x86_CMPS; // compare_string_operands
    logic o_opcode_x86_CMPXCHG; // compare_and_exchange
    logic o_opcode_x86_CPUID; // CPU_identification
    logic o_opcode_x86_CWD; // convert_word_to_double
    logic o_opcode_x86_CWDE; // convert_word_to_double
    logic o_opcode_x86_DAA; // decimal_adjust_AL_after_add
    logic o_opcode_x86_DAS; // decimal_adjust_AL_after_sub
    logic o_opcode_x86_DEC_reg_mem;
    logic o_opcode_x86_DEC_reg;
    logic o_opcode_x86_DIV_acc_by_reg_mem;
    logic o_opcode_x86_ENTER; // enter_procedure
    logic o_opcode_x86_HLT; // halt
    logic o_opcode_x86_IDIV_acc_by_reg_mem;
    logic o_opcode_x86_IMUL_acc_with_reg_mem;
    logic o_opcode_x86_IMUL_reg_with_reg_mem;
    logic o_opcode_x86_IMUL_reg_mem_with_imm_to_reg;
    logic o_opcode_x86_IN_port_fixed;
    logic o_opcode_x86_IN_port_variable;
    logic o_opcode_x86_INC_reg_mem;
    logic o_opcode_x86_INC_reg;
    logic o_opcode_x86_INS; // input_from_DX_port
    logic o_opcode_str_w;
    logic o_opcode_x86_INT_n; // interrupt_type
    logic o_opcode_x86_INT_3; // interrupt_type
    logic o_opcode_x86_INT_4; // interrupt_type
    logic o_opcode_x86_INVD; // invalidate_cache
    logic o_opcode_x86_INVLPG; // invalidate_TLB_entry
    logic o_opcode_x86_INVPCID; // invalidate_process_ctx_id_without_pfx_operand_size
    logic o_opcode_x86_IRET; // interrupt_return
    logic o_opcode_x86_Jcc_short; // jump_if_cond_is_met
    logic o_opcode_x86_Jcc_near; // jump_if_cond_is_met
    logic o_opcode_x86_JCXZ; // jump_on_CX_zero
    logic o_opcode_x86_JMP_to_same_segment_short;
    logic o_opcode_x86_JMP_to_same_segment_direct;
    logic o_opcode_x86_JMP_to_same_segment_indirect;
    logic o_opcode_x86_JMP_to_other_segment_direct;
    logic o_opcode_x86_JMP_to_other_segment_indirect;
    logic o_opcode_x86_LAHF; // load_flags_to_ah
    logic o_opcode_x86_LAR; // load_access_rights_byte
    logic o_opcode_x86_LDS; // load_pointer_to_DS
    logic o_opcode_x86_LEA; // load_effective_address_to_reg
    logic o_opcode_x86_LEAVE; // high_level_procedure_exit
    logic o_opcode_x86_LES; // load_pointer_to_ES
    logic o_opcode_x86_LFS; // load_pointer_to_FS
    logic o_opcode_x86_LGDT; // load_global_descriptor_table_reg
    logic o_opcode_x86_LGS; // load_pointer_to_GS
    logic o_opcode_x86_LIDT; // load_interrupt_descriptor_table_reg
    logic o_opcode_x86_LLDT; // load_local_descriptor_table_reg
    logic o_opcode_x86_LMSW; // load_status_word
    logic o_opcode_x86_LODS; // load_string_operand
    logic o_opcode_x86_LOOP; // count
    logic o_opcode_x86_LOOPZ; // count_while_zero
    logic o_opcode_x86_LOOPNZ; // count_while_not_zero
    logic o_opcode_x86_LSL; // load_segment_limit
    logic o_opcode_x86_LSS; // load_pointer_to_SS
    logic o_opcode_x86_LTR; // load_task_register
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
    logic o_opcode_x86_MOVBE_reg_mem_to_reg; // move_data_after_swapping_bytes
    logic o_opcode_x86_MOVBE_reg_to_reg_mem; // move_data_after_swapping_bytes
    logic o_opcode_x86_MOVS; // move_data_from_string_to_string
    logic o_opcode_x86_MOVSX_reg_mem_to_reg; // move_with_sign_extend
    logic o_opcode_x86_MOVZX_reg_mem_to_reg; // move_with_zero_extend
    logic o_opcode_x86_MUL_acc_with_reg_mem;
    logic o_opcode_x86_NEG; // two_s_complement_negation
    logic o_opcode_x86_NOP; // no_operation
    logic o_opcode_x86_NOP_multibyte; // no_operation
    logic o_opcode_x86_NOT; // one_s_complement_negation
    logic o_opcode_x86_OR_reg_to_reg_mem;
    logic o_opcode_x86_OR_reg_mem_to_reg;
    logic o_opcode_x86_OR_imm_to_reg_mem;
    logic o_opcode_x86_OR_imm_to_acc;
    logic o_opcode_x86_OUT_port_fixed;
    logic o_opcode_x86_OUT_port_variable;
    logic o_opcode_x86_OUTS; // output_string
    logic o_opcode_x86_POP_reg_mem;
    logic o_opcode_x86_POP_reg;
    logic o_opcode_x86_POP_sreg_2;
    logic o_opcode_x86_POP_sreg_3;
    logic o_opcode_x86_POPA; // popa_gpr
    logic o_opcode_x86_POPF; // popf_flags
    logic o_opcode_x86_PUSH_reg_mem;
    logic o_opcode_x86_PUSH_reg;
    logic o_opcode_x86_PUSH_sreg_2;
    logic o_opcode_x86_PUSH_sreg_3;
    logic o_opcode_x86_PUSH_imm;
    logic o_opcode_x86_PUSHA; // pusha_gpr
    logic o_opcode_x86_PUSHF; // pushf_flags
    logic o_opcode_x86_RCL_reg_mem_by_1;
    logic o_opcode_x86_RCL_reg_mem_by_CL;
    logic o_opcode_x86_RCL_reg_mem_by_imm;
    logic o_opcode_x86_RCR_reg_mem_by_1;
    logic o_opcode_x86_RCR_reg_mem_by_CL;
    logic o_opcode_x86_RCR_reg_mem_by_imm;
    logic o_opcode_x86_RDMSR; // read_from_model_specific_reg
    logic o_opcode_x86_RDPMC; // read_performance_monitoring_counters
    logic o_opcode_x86_RDTSC; // read_time_stamp_counter
    logic o_opcode_x86_RDTSCP; // read_time_stamp_counter_and_processor_id
    logic o_opcode_x86_RET_near; // ret
    logic o_opcode_x86_RET_near_imm; // ret
    logic o_opcode_x86_RET_far; // ret
    logic o_opcode_x86_RET_far_imm; // ret
    logic o_opcode_x86_ROL_reg_mem_by_1;
    logic o_opcode_x86_ROL_reg_mem_by_CL;
    logic o_opcode_x86_ROL_reg_mem_by_imm;
    logic o_opcode_x86_ROR_reg_mem_by_1;
    logic o_opcode_x86_ROR_reg_mem_by_CL;
    logic o_opcode_x86_ROR_reg_mem_by_imm;
    logic o_opcode_x86_RSM; // resume_from_system_management_mode
    logic o_opcode_x86_SAHF; // store_ah_to_flags
    logic o_opcode_x86_SAR_reg_mem_by_1;
    logic o_opcode_x86_SAR_reg_mem_by_CL;
    logic o_opcode_x86_SAR_reg_mem_by_imm;
    logic o_opcode_x86_SBB_reg_to_reg_mem;
    logic o_opcode_x86_SBB_reg_mem_to_reg;
    logic o_opcode_x86_SBB_imm_to_reg_mem;
    logic o_opcode_x86_SBB_imm_to_acc;
    logic o_opcode_x86_SCAS; // scan_string
    logic o_opcode_x86_SETcc; // byte_set_on_condition
    logic o_opcode_x86_SGDT; // store_global_descriptor_table_register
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
    logic o_opcode_x86_SIDT; // store_interrupt_descriptor_table_register
    logic o_opcode_x86_SLDT; // store_local_descriptor_table_register
    logic o_opcode_x86_SMSW; // store_machine_status_word
    logic o_opcode_x86_STC; // carry
    logic o_opcode_x86_STD; // dir
    logic o_opcode_x86_STI; // int_en
    logic o_opcode_x86_STOS; // store_string_data
    logic o_opcode_x86_STR; // store_task_register
    logic o_opcode_x86_SUB_reg_to_reg_mem;
    logic o_opcode_x86_SUB_reg_mem_to_reg;
    logic o_opcode_x86_SUB_imm_to_reg_mem;
    logic o_opcode_x86_SUB_imm_to_acc;
    logic o_opcode_x86_TEST_reg_mem_and_reg;
    logic o_opcode_x86_TEST_imm_and_reg_mem;
    logic o_opcode_x86_TEST_imm_to_acc;
    logic o_opcode_x86_UD0; // undefined_instruction
    logic o_opcode_x86_UD1; // undefined_instruction
    logic o_opcode_x86_UD2; // undefined_instruction
    logic o_opcode_x86_VERR; // verify_a_segment_for_reading
    logic o_opcode_x86_VERW; // verify_a_segment_for_writing
    logic o_opcode_x86_WAIT; // wait
    logic o_opcode_x86_WBINVD; // writeback_and_invalidate_data_cache
    logic o_opcode_x86_WRMSR; // write_to_model_specific_register
    logic o_opcode_x86_XADD; // exchange_and_add
    logic o_opcode_x86_XCHG_reg_mem_with_reg;
    logic o_opcode_x86_XCHG_reg_with_acc_short;
    logic o_opcode_x86_XLAT; // table_look_up_translation
    logic o_opcode_x86_XOR_reg_to_reg_mem;
    logic o_opcode_x86_XOR_reg_mem_to_reg;
    logic o_opcode_x86_XOR_imm_to_reg_mem;
    logic o_opcode_x86_XOR_imm_to_acc;
    logic o_opcode_x86_CMOVcc; // conditional_move
    logic o_opcode_x86_CMPXCHG8B; // compare_and_exchange_8_bytes
    logic o_opcode_x86_SYSENTER; // fast_system_call
    logic o_opcode_x86_SYSEXIT; // fast_system_return
    logic o_opcode_x86_FXSAVE; // save_FPU_MMX_state
    logic o_opcode_x86_FXRSTOR; // restore_FPU_MMX_state

    dec_x86_opcode u_dut (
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
        .o_opcode_x86_ARPL                           (o_opcode_x86_ARPL),
        .o_opcode_x86_BOUND                          (o_opcode_x86_BOUND),
        .o_opcode_x86_BSF                            (o_opcode_x86_BSF),
        .o_opcode_x86_BSR                            (o_opcode_x86_BSR),
        .o_opcode_x86_BSWAP                          (o_opcode_x86_BSWAP),
        .o_opcode_x86_BT_reg_mem_with_imm            (o_opcode_x86_BT_reg_mem_with_imm),
        .o_opcode_x86_BT_reg_mem_with_reg            (o_opcode_x86_BT_reg_mem_with_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm           (o_opcode_x86_BTC_reg_mem_with_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg           (o_opcode_x86_BTC_reg_mem_with_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm           (o_opcode_x86_BTR_reg_mem_with_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg           (o_opcode_x86_BTR_reg_mem_with_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm           (o_opcode_x86_BTS_reg_mem_with_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg           (o_opcode_x86_BTS_reg_mem_with_reg),
        .o_opcode_x86_CALL_in_same_segment_direct    (o_opcode_x86_CALL_in_same_segment_direct),
        .o_opcode_x86_CALL_in_same_segment_indirect  (o_opcode_x86_CALL_in_same_segment_indirect),
        .o_opcode_x86_CALL_in_other_segment_direct   (o_opcode_x86_CALL_in_other_segment_direct),
        .o_opcode_x86_CALL_in_other_segment_indirect (o_opcode_x86_CALL_in_other_segment_indirect),
        .o_opcode_x86_CBW                            (o_opcode_x86_CBW),
        .o_opcode_x86_CDQ                            (o_opcode_x86_CDQ),
        .o_opcode_x86_CLC                            (o_opcode_x86_CLC),
        .o_opcode_x86_CLD                            (o_opcode_x86_CLD),
        .o_opcode_x86_CLI                            (o_opcode_x86_CLI),
        .o_opcode_x86_CLTS                           (o_opcode_x86_CLTS),
        .o_opcode_x86_CMC                            (o_opcode_x86_CMC),
        .o_opcode_x86_CMP_mem_with_reg               (o_opcode_x86_CMP_mem_with_reg),
        .o_opcode_x86_CMP_reg_with_mem               (o_opcode_x86_CMP_reg_with_mem),
        .o_opcode_x86_CMP_imm_with_reg_mem           (o_opcode_x86_CMP_imm_with_reg_mem),
        .o_opcode_x86_CMP_imm_to_acc                 (o_opcode_x86_CMP_imm_to_acc),
        .o_opcode_x86_CMPS                           (o_opcode_x86_CMPS),
        .o_opcode_x86_CMPXCHG                        (o_opcode_x86_CMPXCHG),
        .o_opcode_x86_CPUID                          (o_opcode_x86_CPUID),
        .o_opcode_x86_CWD                            (o_opcode_x86_CWD),
        .o_opcode_x86_CWDE                           (o_opcode_x86_CWDE),
        .o_opcode_x86_DAA                            (o_opcode_x86_DAA),
        .o_opcode_x86_DAS                            (o_opcode_x86_DAS),
        .o_opcode_x86_DEC_reg_mem                    (o_opcode_x86_DEC_reg_mem),
        .o_opcode_x86_DEC_reg                        (o_opcode_x86_DEC_reg),
        .o_opcode_x86_DIV_acc_by_reg_mem             (o_opcode_x86_DIV_acc_by_reg_mem),
        .o_opcode_x86_ENTER                          (o_opcode_x86_ENTER),
        .o_opcode_x86_HLT                            (o_opcode_x86_HLT),
        .o_opcode_x86_IDIV_acc_by_reg_mem            (o_opcode_x86_IDIV_acc_by_reg_mem),
        .o_opcode_x86_IMUL_acc_with_reg_mem          (o_opcode_x86_IMUL_acc_with_reg_mem),
        .o_opcode_x86_IMUL_reg_with_reg_mem          (o_opcode_x86_IMUL_reg_with_reg_mem),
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
        .o_opcode_x86_INVD                           (o_opcode_x86_INVD),
        .o_opcode_x86_INVLPG                         (o_opcode_x86_INVLPG),
        .o_opcode_x86_INVPCID                        (o_opcode_x86_INVPCID),
        .o_opcode_x86_IRET                           (o_opcode_x86_IRET),
        .o_opcode_x86_Jcc_short                      (o_opcode_x86_Jcc_short),
        .o_opcode_x86_Jcc_near                       (o_opcode_x86_Jcc_near),
        .o_opcode_x86_JCXZ                           (o_opcode_x86_JCXZ),
        .o_opcode_x86_JMP_to_same_segment_short      (o_opcode_x86_JMP_to_same_segment_short),
        .o_opcode_x86_JMP_to_same_segment_direct     (o_opcode_x86_JMP_to_same_segment_direct),
        .o_opcode_x86_JMP_to_same_segment_indirect   (o_opcode_x86_JMP_to_same_segment_indirect),
        .o_opcode_x86_JMP_to_other_segment_direct    (o_opcode_x86_JMP_to_other_segment_direct),
        .o_opcode_x86_JMP_to_other_segment_indirect  (o_opcode_x86_JMP_to_other_segment_indirect),
        .o_opcode_x86_LAHF                           (o_opcode_x86_LAHF),
        .o_opcode_x86_LAR                            (o_opcode_x86_LAR),
        .o_opcode_x86_LDS                            (o_opcode_x86_LDS),
        .o_opcode_x86_LEA                            (o_opcode_x86_LEA),
        .o_opcode_x86_LEAVE                          (o_opcode_x86_LEAVE),
        .o_opcode_x86_LES                            (o_opcode_x86_LES),
        .o_opcode_x86_LFS                            (o_opcode_x86_LFS),
        .o_opcode_x86_LGDT                           (o_opcode_x86_LGDT),
        .o_opcode_x86_LGS                            (o_opcode_x86_LGS),
        .o_opcode_x86_LIDT                           (o_opcode_x86_LIDT),
        .o_opcode_x86_LLDT                           (o_opcode_x86_LLDT),
        .o_opcode_x86_LMSW                           (o_opcode_x86_LMSW),
        .o_opcode_x86_LODS                           (o_opcode_x86_LODS),
        .o_opcode_x86_LOOP                           (o_opcode_x86_LOOP),
        .o_opcode_x86_LOOPZ                          (o_opcode_x86_LOOPZ),
        .o_opcode_x86_LOOPNZ                         (o_opcode_x86_LOOPNZ),
        .o_opcode_x86_LSL                            (o_opcode_x86_LSL),
        .o_opcode_x86_LSS                            (o_opcode_x86_LSS),
        .o_opcode_x86_LTR                            (o_opcode_x86_LTR),
        .o_opcode_x86_MOV_reg_to_reg_mem             (o_opcode_x86_MOV_reg_to_reg_mem),
        .o_opcode_x86_MOV_reg_mem_to_reg             (o_opcode_x86_MOV_reg_mem_to_reg),
        .o_opcode_x86_MOV_imm_to_reg_mem             (o_opcode_x86_MOV_imm_to_reg_mem),
        .o_opcode_x86_MOV_imm_to_reg                 (o_opcode_x86_MOV_imm_to_reg),
        .o_opcode_x86_MOV_mem_to_acc                 (o_opcode_x86_MOV_mem_to_acc),
        .o_opcode_x86_MOV_acc_to_mem                 (o_opcode_x86_MOV_acc_to_mem),
        .o_opcode_x86_MOV_CR_from_reg                (o_opcode_x86_MOV_CR_from_reg),
        .o_opcode_x86_MOV_reg_from_CR                (o_opcode_x86_MOV_reg_from_CR),
        .o_opcode_x86_MOV_DR_from_reg                (o_opcode_x86_MOV_DR_from_reg),
        .o_opcode_x86_MOV_reg_from_DR                (o_opcode_x86_MOV_reg_from_DR),
        .o_opcode_x86_MOV_TR_from_reg                (o_opcode_x86_MOV_TR_from_reg),
        .o_opcode_x86_MOV_reg_from_TR                (o_opcode_x86_MOV_reg_from_TR),
        .o_opcode_x86_MOV_reg_mem_to_sreg            (o_opcode_x86_MOV_reg_mem_to_sreg),
        .o_opcode_x86_MOV_sreg_to_reg_mem            (o_opcode_x86_MOV_sreg_to_reg_mem),
        .o_opcode_x86_MOVBE_reg_mem_to_reg           (o_opcode_x86_MOVBE_reg_mem_to_reg),
        .o_opcode_x86_MOVBE_reg_to_reg_mem           (o_opcode_x86_MOVBE_reg_to_reg_mem),
        .o_opcode_x86_MOVS                           (o_opcode_x86_MOVS),
        .o_opcode_x86_MOVSX_reg_mem_to_reg           (o_opcode_x86_MOVSX_reg_mem_to_reg),
        .o_opcode_x86_MOVZX_reg_mem_to_reg           (o_opcode_x86_MOVZX_reg_mem_to_reg),
        .o_opcode_x86_MUL_acc_with_reg_mem           (o_opcode_x86_MUL_acc_with_reg_mem),
        .o_opcode_x86_NEG                            (o_opcode_x86_NEG),
        .o_opcode_x86_NOP                            (o_opcode_x86_NOP),
        .o_opcode_x86_NOP_multibyte                  (o_opcode_x86_NOP_multibyte),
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
        .o_opcode_x86_POP_sreg_3                     (o_opcode_x86_POP_sreg_3),
        .o_opcode_x86_POPA                           (o_opcode_x86_POPA),
        .o_opcode_x86_POPF                           (o_opcode_x86_POPF),
        .o_opcode_x86_PUSH_reg_mem                   (o_opcode_x86_PUSH_reg_mem),
        .o_opcode_x86_PUSH_reg                       (o_opcode_x86_PUSH_reg),
        .o_opcode_x86_PUSH_sreg_2                    (o_opcode_x86_PUSH_sreg_2),
        .o_opcode_x86_PUSH_sreg_3                    (o_opcode_x86_PUSH_sreg_3),
        .o_opcode_x86_PUSH_imm                       (o_opcode_x86_PUSH_imm),
        .o_opcode_x86_PUSHA                          (o_opcode_x86_PUSHA),
        .o_opcode_x86_PUSHF                          (o_opcode_x86_PUSHF),
        .o_opcode_x86_RCL_reg_mem_by_1               (o_opcode_x86_RCL_reg_mem_by_1),
        .o_opcode_x86_RCL_reg_mem_by_CL              (o_opcode_x86_RCL_reg_mem_by_CL),
        .o_opcode_x86_RCL_reg_mem_by_imm             (o_opcode_x86_RCL_reg_mem_by_imm),
        .o_opcode_x86_RCR_reg_mem_by_1               (o_opcode_x86_RCR_reg_mem_by_1),
        .o_opcode_x86_RCR_reg_mem_by_CL              (o_opcode_x86_RCR_reg_mem_by_CL),
        .o_opcode_x86_RCR_reg_mem_by_imm             (o_opcode_x86_RCR_reg_mem_by_imm),
        .o_opcode_x86_RDMSR                          (o_opcode_x86_RDMSR),
        .o_opcode_x86_RDPMC                          (o_opcode_x86_RDPMC),
        .o_opcode_x86_RDTSC                          (o_opcode_x86_RDTSC),
        .o_opcode_x86_RDTSCP                         (o_opcode_x86_RDTSCP),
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
        .o_opcode_x86_RSM                            (o_opcode_x86_RSM),
        .o_opcode_x86_SAHF                           (o_opcode_x86_SAHF),
        .o_opcode_x86_SAR_reg_mem_by_1               (o_opcode_x86_SAR_reg_mem_by_1),
        .o_opcode_x86_SAR_reg_mem_by_CL              (o_opcode_x86_SAR_reg_mem_by_CL),
        .o_opcode_x86_SAR_reg_mem_by_imm             (o_opcode_x86_SAR_reg_mem_by_imm),
        .o_opcode_x86_SBB_reg_to_reg_mem             (o_opcode_x86_SBB_reg_to_reg_mem),
        .o_opcode_x86_SBB_reg_mem_to_reg             (o_opcode_x86_SBB_reg_mem_to_reg),
        .o_opcode_x86_SBB_imm_to_reg_mem             (o_opcode_x86_SBB_imm_to_reg_mem),
        .o_opcode_x86_SBB_imm_to_acc                 (o_opcode_x86_SBB_imm_to_acc),
        .o_opcode_x86_SCAS                           (o_opcode_x86_SCAS),
        .o_opcode_x86_SETcc                          (o_opcode_x86_SETcc),
        .o_opcode_x86_SGDT                           (o_opcode_x86_SGDT),
        .o_opcode_x86_SHL_reg_mem_by_1               (o_opcode_x86_SHL_reg_mem_by_1),
        .o_opcode_x86_SHL_reg_mem_by_CL              (o_opcode_x86_SHL_reg_mem_by_CL),
        .o_opcode_x86_SHL_reg_mem_by_imm             (o_opcode_x86_SHL_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_imm            (o_opcode_x86_SHLD_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL             (o_opcode_x86_SHLD_reg_mem_by_CL),
        .o_opcode_x86_SHR_reg_mem_by_1               (o_opcode_x86_SHR_reg_mem_by_1),
        .o_opcode_x86_SHR_reg_mem_by_CL              (o_opcode_x86_SHR_reg_mem_by_CL),
        .o_opcode_x86_SHR_reg_mem_by_imm             (o_opcode_x86_SHR_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_imm            (o_opcode_x86_SHRD_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL             (o_opcode_x86_SHRD_reg_mem_by_CL),
        .o_opcode_x86_SIDT                           (o_opcode_x86_SIDT),
        .o_opcode_x86_SLDT                           (o_opcode_x86_SLDT),
        .o_opcode_x86_SMSW                           (o_opcode_x86_SMSW),
        .o_opcode_x86_STC                            (o_opcode_x86_STC),
        .o_opcode_x86_STD                            (o_opcode_x86_STD),
        .o_opcode_x86_STI                            (o_opcode_x86_STI),
        .o_opcode_x86_STOS                           (o_opcode_x86_STOS),
        .o_opcode_x86_STR                            (o_opcode_x86_STR),
        .o_opcode_x86_SUB_reg_to_reg_mem             (o_opcode_x86_SUB_reg_to_reg_mem),
        .o_opcode_x86_SUB_reg_mem_to_reg             (o_opcode_x86_SUB_reg_mem_to_reg),
        .o_opcode_x86_SUB_imm_to_reg_mem             (o_opcode_x86_SUB_imm_to_reg_mem),
        .o_opcode_x86_SUB_imm_to_acc                 (o_opcode_x86_SUB_imm_to_acc),
        .o_opcode_x86_TEST_reg_mem_and_reg           (o_opcode_x86_TEST_reg_mem_and_reg),
        .o_opcode_x86_TEST_imm_and_reg_mem           (o_opcode_x86_TEST_imm_and_reg_mem),
        .o_opcode_x86_TEST_imm_to_acc                (o_opcode_x86_TEST_imm_to_acc),
        .o_opcode_x86_UD0                            (o_opcode_x86_UD0),
        .o_opcode_x86_UD1                            (o_opcode_x86_UD1),
        .o_opcode_x86_UD2                            (o_opcode_x86_UD2),
        .o_opcode_x86_VERR                           (o_opcode_x86_VERR),
        .o_opcode_x86_VERW                           (o_opcode_x86_VERW),
        .o_opcode_x86_WAIT                           (o_opcode_x86_WAIT),
        .o_opcode_x86_WBINVD                         (o_opcode_x86_WBINVD),
        .o_opcode_x86_WRMSR                          (o_opcode_x86_WRMSR),
        .o_opcode_x86_XADD                           (o_opcode_x86_XADD),
        .o_opcode_x86_XCHG_reg_mem_with_reg          (o_opcode_x86_XCHG_reg_mem_with_reg),
        .o_opcode_x86_XCHG_reg_with_acc_short        (o_opcode_x86_XCHG_reg_with_acc_short),
        .o_opcode_x86_XLAT                           (o_opcode_x86_XLAT),
        .o_opcode_x86_XOR_reg_to_reg_mem             (o_opcode_x86_XOR_reg_to_reg_mem),
        .o_opcode_x86_XOR_reg_mem_to_reg             (o_opcode_x86_XOR_reg_mem_to_reg),
        .o_opcode_x86_XOR_imm_to_reg_mem             (o_opcode_x86_XOR_imm_to_reg_mem),
        .o_opcode_x86_XOR_imm_to_acc                 (o_opcode_x86_XOR_imm_to_acc),
        .o_opcode_x86_CMOVcc                         (o_opcode_x86_CMOVcc),
        .o_opcode_x86_CMPXCHG8B                      (o_opcode_x86_CMPXCHG8B),
        .o_opcode_x86_SYSENTER                       (o_opcode_x86_SYSENTER),
        .o_opcode_x86_SYSEXIT                        (o_opcode_x86_SYSEXIT),
        .o_opcode_x86_FXSAVE                         (o_opcode_x86_FXSAVE),
        .o_opcode_x86_FXRSTOR                        (o_opcode_x86_FXRSTOR),
        .i_instruction                               (i_instruction)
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
        if (!o_opcode_x86_NOP) begin
            $display("FAIL NOP hit");
            $finish(1);
        end

        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h40;
        i_instruction[2] = 8'hC1;
        #1;
        if (!o_opcode_x86_CMOVcc) begin
            $display("FAIL CMOVcc hit");
            $finish(1);
        end

        i_instruction[1] = 8'hC7;
        i_instruction[2] = 8'hC8;
        #1;
        if (!o_opcode_x86_CMPXCHG8B) begin
            $display("FAIL CMPXCHG8B hit");
            $finish(1);
        end

        i_instruction[1] = 8'h34;
        #1;
        if (!o_opcode_x86_SYSENTER) begin
            $display("FAIL SYSENTER hit");
            $finish(1);
        end

        $display("PASS dec_x86_opcode_tb");
        $finish;
    end

endmodule
