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
//  File        : dec.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : 3-stage pipelined x86 instruction decoder (prefix -> opcode -> operand)
// ----------------------------------------------------------------------------
//  Module Overview:
//  Three-stage pipelined x86 instruction decoder covering prefix, opcode and
//  operand decode with length/consumed-byte tracking.
// ============================================================================

`include "openx86_defs.h.sv"

module dec (
    // =========================
    // IFU to DEC handshake
    // =========================
    input  logic [15: 0][ 7: 0] i_ifu_instruction,
    input  logic                i_ifu_instruction_valid,
    input  logic                i_ifu_segment_fault,
    input  logic [ 5: 0]        i_ifu_fifo_count,
    input  logic [31: 0]        i_ifu_eip,
    output logic                o_ifu_dec_ready,
    output logic                o_ifu_dec_fire,
    output logic [ 3: 0]        o_ifu_dec_consume_bytes,
    output logic                o_ifu_dec_error,

    // =========================
    // DEC to UOP handshake
    // =========================
    output logic o_uop_stage2_valid,
    input  logic i_uop_stage2_ready,
    // Pipeline stall (EXU memory/multicycle): fire is held during the stall and the FSM stays in READY:
    // fire is the decode consumption event; all four parties (FSM advance, IFU EIP, IFU pop, queue push) must
    // agree on the same cycle, otherwise a stall-cycle fire leaves IFU unconsumed and the decoder decodes the same instruction twice.
    input  logic i_dec_stall,
    input  logic i_uop_flush,

    // CS.D / default operand+address size (0=16-bit, 1=32-bit)
    input  logic                i_default_size_32,

    // =========================
    // Decoded opcode outputs (to uop)
    // =========================
    output logic         o_opcode_aaa,
    output logic         o_opcode_aad,
    output logic         o_opcode_aam,
    output logic         o_opcode_aas,
    output logic         o_opcode_adc_reg_to_reg_mem,
    output logic         o_opcode_adc_reg_mem_to_reg,
    output logic         o_opcode_adc_imm_to_reg_mem,
    output logic         o_opcode_adc_imm_to_acc,
    output logic         o_opcode_add_reg_to_reg_mem,
    output logic         o_opcode_add_reg_mem_to_reg,
    output logic         o_opcode_add_imm_to_reg_mem,
    output logic         o_opcode_add_imm_to_acc,
    output logic         o_opcode_and_reg_to_reg_mem,
    output logic         o_opcode_and_reg_mem_to_reg,
    output logic         o_opcode_and_imm_to_reg_mem,
    output logic         o_opcode_and_imm_to_acc,
    output logic         o_opcode_arpl,
    output logic         o_opcode_bound,
    output logic         o_opcode_bsf,
    output logic         o_opcode_bsr,
    output logic         o_opcode_bswap,
    output logic         o_opcode_bt_imm,
    output logic         o_opcode_bt_reg,
    output logic         o_opcode_btc_imm,
    output logic         o_opcode_btc_reg,
    output logic         o_opcode_btr_imm,
    output logic         o_opcode_btr_reg,
    output logic         o_opcode_bts_imm,
    output logic         o_opcode_bts_reg,
    output logic         o_opcode_call_near_direct,
    output logic         o_opcode_call_near_indirect,
    output logic         o_opcode_call_far_direct,
    output logic         o_opcode_call_far_indirect,
    output logic         o_opcode_cbw,
    output logic         o_opcode_cdq,
    output logic         o_opcode_clc,
    output logic         o_opcode_cld,
    output logic         o_opcode_cli,
    output logic         o_opcode_clts,
    output logic         o_opcode_cmc,
    output logic         o_opcode_cmp_mem_reg,
    output logic         o_opcode_cmp_reg_mem,
    output logic         o_opcode_cmp_imm_reg_mem,
    output logic         o_opcode_cmp_imm_acc,
    output logic         o_opcode_cmps,
    output logic         o_opcode_cmpxchg,
    output logic         o_opcode_cpuid,
    output logic         o_opcode_cwd,
    output logic         o_opcode_cwde,
    output logic         o_opcode_daa,
    output logic         o_opcode_das,
    output logic         o_opcode_dec_reg_mem,
    output logic         o_opcode_dec_reg,
    output logic         o_opcode_div,
    output logic         o_opcode_hlt,
    output logic         o_opcode_idiv,
    output logic         o_opcode_imul_acc,
    output logic         o_opcode_imul_reg,
    output logic         o_opcode_imul_imm,
    output logic         o_opcode_in_fixed,
    output logic         o_opcode_in_var,
    output logic         o_opcode_inc_reg_mem,
    output logic         o_opcode_inc_reg,
    output logic         o_opcode_ins,
    output logic         o_opcode_str_w,
    output logic         o_opcode_int_n,
    output logic         o_opcode_int_3,
    output logic         o_opcode_int_4,
    output logic         o_opcode_invd,
    output logic         o_opcode_invlpg,
    output logic         o_opcode_invpcid,
    output logic         o_opcode_iret,
    output logic         o_opcode_jcc_short,
    output logic         o_opcode_jcc_near,
    output logic         o_opcode_jcxz,
    output logic         o_opcode_jmp_short,
    output logic         o_opcode_jmp_near_direct,
    output logic         o_opcode_jmp_near_indirect,
    output logic         o_opcode_jmp_far_direct,
    output logic         o_opcode_jmp_far_indirect,
    output logic         o_opcode_lahf,
    output logic         o_opcode_lar,
    output logic         o_opcode_lds,
    output logic         o_opcode_lea,
    output logic         o_opcode_enter,
    output logic         o_opcode_leave,
    output logic         o_opcode_les,
    output logic         o_opcode_lfs,
    output logic         o_opcode_lgdt,
    output logic         o_opcode_lgs,
    output logic         o_opcode_lidt,
    output logic         o_opcode_lldt,
    output logic         o_opcode_lmsw,
    output logic         o_opcode_lods,
    output logic         o_opcode_loop,
    output logic         o_opcode_loopz,
    output logic         o_opcode_loopnz,
    output logic         o_opcode_lsl,
    output logic         o_opcode_lss,
    output logic         o_opcode_ltr,
    output logic         o_opcode_mov_reg_to_reg_mem,
    output logic         o_opcode_mov_reg_mem_to_reg,
    output logic         o_opcode_mov_imm_to_reg_mem,
    output logic         o_opcode_mov_imm_to_reg,
    output logic         o_opcode_mov_mem_to_acc,
    output logic         o_opcode_mov_acc_to_mem,
    output logic         o_opcode_mov_cr_from_reg,
    output logic         o_opcode_mov_reg_from_cr,
    output logic         o_opcode_mov_dr_from_reg,
    output logic         o_opcode_mov_reg_from_dr,
    output logic         o_opcode_mov_tr_from_reg,
    output logic         o_opcode_mov_reg_from_tr,
    output logic         o_opcode_mov_reg_mem_to_sreg,
    output logic         o_opcode_mov_sreg_to_reg_mem,
    output logic         o_opcode_movbe_mem_reg,
    output logic         o_opcode_movbe_reg_mem,
    output logic         o_opcode_movs,
    output logic         o_opcode_movsx,
    output logic         o_opcode_movzx,
    output logic         o_opcode_mul,
    output logic         o_opcode_neg,
    output logic         o_opcode_nop,
    output logic         o_opcode_nop_multibyte,
    output logic         o_opcode_not,
    output logic         o_opcode_or_reg_to_reg_mem,
    output logic         o_opcode_or_reg_mem_to_reg,
    output logic         o_opcode_or_imm_to_reg_mem,
    output logic         o_opcode_or_imm_to_acc,
    output logic         o_opcode_out_fixed,
    output logic         o_opcode_out_var,
    output logic         o_opcode_outs,
    output logic         o_opcode_pop_reg_mem,
    output logic         o_opcode_pop_reg,
    output logic         o_opcode_pop_sreg_2,
    output logic         o_opcode_pop_sreg_3,
    output logic         o_opcode_popa,
    output logic         o_opcode_popf,
    output logic         o_opcode_push_reg_mem,
    output logic         o_opcode_push_reg,
    output logic         o_opcode_push_sreg_2,
    output logic         o_opcode_push_sreg_3,
    output logic         o_opcode_push_imm,
    output logic         o_opcode_pusha,
    output logic         o_opcode_pushf,
    output logic         o_opcode_rcl_1,
    output logic         o_opcode_rcl_cl,
    output logic         o_opcode_rcl_imm,
    output logic         o_opcode_rcr_1,
    output logic         o_opcode_rcr_cl,
    output logic         o_opcode_rcr_imm,
    output logic         o_opcode_rdmsr,
    output logic         o_opcode_rdpmc,
    output logic         o_opcode_rdtsc,
    output logic         o_opcode_rdtscp,
    output logic         o_opcode_ret_near,
    output logic         o_opcode_ret_near_imm,
    output logic         o_opcode_ret_far,
    output logic         o_opcode_ret_far_imm,
    output logic         o_opcode_rol_1,
    output logic         o_opcode_rol_cl,
    output logic         o_opcode_rol_imm,
    output logic         o_opcode_ror_1,
    output logic         o_opcode_ror_cl,
    output logic         o_opcode_ror_imm,
    output logic         o_opcode_rsm,
    output logic         o_opcode_sahf,
    output logic         o_opcode_sar_1,
    output logic         o_opcode_sar_cl,
    output logic         o_opcode_sar_imm,
    output logic         o_opcode_sbb_reg_to_reg_mem,
    output logic         o_opcode_sbb_reg_mem_to_reg,
    output logic         o_opcode_sbb_imm_to_reg_mem,
    output logic         o_opcode_sbb_imm_to_acc,
    output logic         o_opcode_scas,
    output logic         o_opcode_setcc,
    output logic         o_opcode_sgdt,
    output logic         o_opcode_shl_1,
    output logic         o_opcode_shl_cl,
    output logic         o_opcode_shl_imm,
    output logic         o_opcode_shld_imm,
    output logic         o_opcode_shld_cl,
    output logic         o_opcode_shr_1,
    output logic         o_opcode_shr_cl,
    output logic         o_opcode_shr_imm,
    output logic         o_opcode_shrd_imm,
    output logic         o_opcode_shrd_cl,
    output logic         o_opcode_sidt,
    output logic         o_opcode_sldt,
    output logic         o_opcode_smsw,
    output logic         o_opcode_stc,
    output logic         o_opcode_std,
    output logic         o_opcode_sti,
    output logic         o_opcode_stos,
    output logic         o_opcode_str,
    output logic         o_opcode_sub_reg_to_reg_mem,
    output logic         o_opcode_sub_reg_mem_to_reg,
    output logic         o_opcode_sub_imm_to_reg_mem,
    output logic         o_opcode_sub_imm_to_acc,
    output logic         o_opcode_test_reg_mem,
    output logic         o_opcode_test_imm_reg_mem,
    output logic         o_opcode_test_imm_acc,
    output logic         o_opcode_ud0,
    output logic         o_opcode_ud1,
    output logic         o_opcode_ud2,
    output logic         o_opcode_verr,
    output logic         o_opcode_verw,
    output logic         o_opcode_wait,
    output logic         o_opcode_wbinvd,
    output logic         o_opcode_wrmsr,
    output logic         o_opcode_xadd,
    output logic         o_opcode_xchg_reg_mem,
    output logic         o_opcode_xchg_acc,
    output logic         o_opcode_xlat,
    output logic         o_opcode_xor_reg_to_reg_mem,
    output logic         o_opcode_xor_reg_mem_to_reg,
    output logic         o_opcode_xor_imm_to_reg_mem,
    output logic         o_opcode_xor_imm_to_acc,
    output logic         o_opcode_x87_esc,
    output logic [ 5: 0] o_x87_exe_subop,
    output logic [ 2: 0] o_x87_sti,
    output logic         o_x87_mem_access,
    output logic         o_x87_is_store,
    output logic         o_x87_mem64,
    output logic [10: 0] o_x87_opcode,
    output logic [ 1: 0] o_x87_int_mem,
    output logic         o_opcode_mmx_any,
    output logic         o_opcode_mmx_emms,
    output logic         o_opcode_sse_any,
    output logic         o_opcode_mmx_MOVQ_move_64_bit,
    output logic         o_opcode_mmx_MOVD_move_32_bit,
    output logic         o_opcode_mmx_PADDB_add_packed_8_bit,
    output logic         o_opcode_mmx_PADDW_add_packed_16_bit,
    output logic         o_opcode_mmx_PADDD_add_packed_32_bit,
    output logic         o_opcode_mmx_PADDQ_add_packed_64_bit,
    output logic         o_opcode_mmx_PSUBB_subtract_packed_8_bit,
    output logic         o_opcode_mmx_PSUBW_subtract_packed_16_bit,
    output logic         o_opcode_mmx_PSUBD_subtract_packed_32_bit,
    output logic         o_opcode_mmx_PSUBQ_subtract_packed_64_bit,
    output logic         o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation,
    output logic         o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation,
    output logic         o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation,
    output logic         o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation,
    output logic         o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation,
    output logic         o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation,
    output logic         o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation,
    output logic         o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation,
    output logic         o_opcode_mmx_PMULLW_multiply_packed_16_bit_low,
    output logic         o_opcode_mmx_PMULHW_multiply_packed_16_bit_high,
    output logic         o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit,
    output logic         o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal,
    output logic         o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal,
    output logic         o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal,
    output logic         o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater,
    output logic         o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater,
    output logic         o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater,
    output logic         o_opcode_mmx_PAND_bitwise_and,
    output logic         o_opcode_mmx_PANDN_bitwise_and_not,
    output logic         o_opcode_mmx_POR_bitwise_or,
    output logic         o_opcode_mmx_PXOR_bitwise_xor,
    output logic         o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit,
    output logic         o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit,
    output logic         o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit,
    output logic         o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit,
    output logic         o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit,
    output logic         o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit,
    output logic         o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit,
    output logic         o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit,
    output logic         o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm,
    output logic         o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm,
    output logic         o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm,
    output logic         o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm,
    output logic         o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm,
    output logic         o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm,
    output logic         o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm,
    output logic         o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm,
    output logic         o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8,
    output logic         o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16,
    output logic         o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8,
    output logic         o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16,
    output logic         o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32,
    output logic         o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64,
    output logic         o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16,
    output logic         o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32,
    output logic         o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64,
    output logic         o_opcode_mmx_EMMS_empty_MMX_state,
    output logic         o_opcode_sse_MOVAPS,
    output logic         o_opcode_sse_MOVUPS,
    output logic         o_opcode_sse_MOVSS,
    output logic         o_opcode_sse_MOVLPS,
    output logic         o_opcode_sse_MOVHPS,
    output logic         o_opcode_sse_MOVHLPS,
    output logic         o_opcode_sse_MOVLHPS,
    output logic         o_opcode_sse_MOVNTPS,
    output logic         o_opcode_sse_MOVMSKPS,
    output logic         o_opcode_sse_ADDPS,
    output logic         o_opcode_sse_ADDSS,
    output logic         o_opcode_sse_SUBPS,
    output logic         o_opcode_sse_SUBSS,
    output logic         o_opcode_sse_MULPS,
    output logic         o_opcode_sse_MULSS,
    output logic         o_opcode_sse_DIVPS,
    output logic         o_opcode_sse_DIVSS,
    output logic         o_opcode_sse_SQRTPS,
    output logic         o_opcode_sse_SQRTSS,
    output logic         o_opcode_sse_RCPPS,
    output logic         o_opcode_sse_RCPSS,
    output logic         o_opcode_sse_RSQRTPS,
    output logic         o_opcode_sse_RSQRTSS,
    output logic         o_opcode_sse_MAXPS,
    output logic         o_opcode_sse_MAXSS,
    output logic         o_opcode_sse_MINPS,
    output logic         o_opcode_sse_MINSS,
    output logic         o_opcode_sse_CMPPS,
    output logic         o_opcode_sse_CMPSS,
    output logic         o_opcode_sse_COMISS,
    output logic         o_opcode_sse_UCOMISS,
    output logic         o_opcode_sse_ANDPS,
    output logic         o_opcode_sse_ANDNPS,
    output logic         o_opcode_sse_ORPS,
    output logic         o_opcode_sse_XORPS,
    output logic         o_opcode_sse_UNPCKLPS,
    output logic         o_opcode_sse_UNPCKHPS,
    output logic         o_opcode_sse_SHUFPS,
    output logic         o_opcode_sse_CVTPI2PS,
    output logic         o_opcode_sse_CVTSI2SS,
    output logic         o_opcode_sse_CVTTPS2PI,
    output logic         o_opcode_sse_CVTTSS2SI,
    output logic         o_opcode_sse_CVTPS2PI,
    output logic         o_opcode_sse_CVTSS2SI,
    output logic         o_opcode_sse_PAVGB,
    output logic         o_opcode_sse_PAVGW,
    output logic         o_opcode_sse_PEXTRW,
    output logic         o_opcode_sse_PINSRW,
    output logic         o_opcode_sse_PMINUB,
    output logic         o_opcode_sse_PMINSW,
    output logic         o_opcode_sse_PMAXUB,
    output logic         o_opcode_sse_PMAXSW,
    output logic         o_opcode_sse_PMOVMSKB,
    output logic         o_opcode_sse_PMULHUW,
    output logic         o_opcode_sse_PSADBW,
    output logic         o_opcode_sse_MASKMOVQ,
    output logic         o_opcode_sse_PSHUFW,
    output logic         o_opcode_sse_MOVNTQ,
    output logic         o_opcode_sse_SFENCE,
    output logic         o_opcode_sse_LDMXCSR,
    output logic         o_opcode_sse_STMXCSR,
    output logic         o_opcode_sse_PREFETCHNTA,
    output logic         o_opcode_sse_PREFETCHT0,
    output logic         o_opcode_sse_PREFETCHT1,
    output logic         o_opcode_sse_PREFETCHT2,
    output logic         o_opcode_x86_CMOVcc_conditional_move,
    output logic         o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes,
    output logic         o_opcode_x86_SYSENTER_fast_system_call,
    output logic         o_opcode_x86_SYSEXIT_fast_system_return,
    output logic         o_opcode_x86_FXSAVE_save_FPU_SSE_state,
    output logic         o_opcode_x86_FXRSTOR_restore_FPU_SSE_state,
    output logic [ 5: 0] o_mmx_subop,
    output logic [ 7: 0] o_sse_subop,
    output logic         o_mmx_mem_store,
    output logic         o_sse_mem_store,
    output logic [ 3: 0] o_tttn,
    output logic [ 2: 0] o_eee,

    // =========================
    // Decoded operand outputs (to uop)
    // =========================
    output logic [31: 0] o_dec_displacement,
    output logic [31: 0] o_dec_immediate,
    output logic         o_dec_base_reg_is_present,
    output logic [ 2: 0] o_dec_base_reg_index,
    output logic         o_dec_index_reg_is_present,
    output logic [ 2: 0] o_dec_index_reg_index,
    output logic [ 2: 0] o_dec_segment_reg_index,
    output logic [ 2: 0] o_dec_target_sreg_index,
    output logic [ 1: 0] o_dec_sib_scale_factor,
    output logic [ 1: 0] o_dec_modrm_mod,
    output logic [ 2: 0] o_gpr_bit_width,
    output logic         o_dec_rep,
    output logic         o_dec_repne,
    output logic         o_dec_opsz_32,
    output logic         o_dec_addrsz_32,

    // =========================
    // Clock and reset
    // =========================
    input  logic clk,
    input  logic rst_n
);

    // ============================================================
    // FSM state definition
    // ============================================================
    typedef enum logic [ 2: 0] {
        LP_STATE_IDLE           = 3'b000,
        LP_STATE_DECODE_PREFIX  = 3'b001,
        LP_STATE_DECODE_OPCODE  = 3'b010,
        LP_STATE_DECODE_OPERAND = 3'b011,
        LP_STATE_READY          = 3'b100
    } dec_state_t;

    // ============================================================
    // Pipeline stage registers
    // ============================================================
    dec_state_t               state_r;
    dec_state_t               state_n;

    logic                     stage1_valid_r;
    logic                     stage1_valid_n;
    logic                     stage1_error_r;
    logic                     stage1_error_n;
    logic [ 3: 0]             stage1_prefix_bytes_r;
    logic [ 3: 0]             stage1_prefix_bytes_n;
    logic                     stage1_group_3_operand_size_r;
    logic                     stage1_group_3_operand_size_n;
    logic                     stage1_group_4_address_size_r;
    logic                     stage1_group_4_address_size_n;

    logic                     stage2_valid_r;
    logic                     stage2_valid_n;
    logic                     stage2_error_r;
    logic                     stage2_error_n;
    logic [ 3: 0]             stage2_prefix_bytes_r;
    logic [ 3: 0]             stage2_prefix_bytes_n;
    logic [ 3: 0]             stage2_opcode_bytes_r;
    logic [ 3: 0]             stage2_opcode_bytes_n;
    logic                     stage2_group_3_operand_size_r;
    logic                     stage2_group_3_operand_size_n;
    logic                     stage2_group_4_address_size_r;
    logic                     stage2_group_4_address_size_n;

    logic                     stage3_valid_r;
    logic                     stage3_valid_n;
    logic                     stage3_error_r;
    logic                     stage3_error_n;
    logic [ 3: 0]             stage3_total_bytes_r;
    logic [ 3: 0]             stage3_total_bytes_n;

    // ============================================================
    // Prefix module outputs
    // ============================================================
    logic                     prefix_group_1_lock_bus;
    logic                     prefix_group_1_repeat_not_equal;
    logic                     prefix_group_1_repeat_equal;
    logic                     prefix_group_1_bound;
    logic                     prefix_group_2_segment_override;
    logic                     prefix_group_2_hint_branch_not_taken;
    logic                     prefix_group_2_hint_branch_taken;
    logic                     prefix_group_3_operand_size;
    logic                     prefix_group_4_address_size;
    logic                     prefix_group_1_is_present;
    logic                     prefix_group_2_is_present;
    logic                     prefix_group_3_is_present;
    logic                     prefix_group_4_is_present;
    logic [ 2: 0]             prefix_segment_override_index;
    logic                     prefix_consume_bytes_prefix_1;
    logic                     prefix_consume_bytes_prefix_2;
    logic                     prefix_consume_bytes_prefix_3;
    logic                     prefix_consume_bytes_prefix_4;
    logic                     prefix_error;

    // ============================================================
    // Opcode module outputs (selected subset)
    // ============================================================
    logic                     opcode_aaa;
    logic                     opcode_aad;
    logic                     opcode_aam;
    logic                     opcode_aas;
    logic                     opcode_adc_reg_to_reg_mem;
    logic                     opcode_adc_reg_mem_to_reg;
    logic                     opcode_adc_imm_to_reg_mem;
    logic                     opcode_adc_imm_to_acc;
    logic                     opcode_add_reg_to_reg_mem;
    logic                     opcode_add_reg_mem_to_reg;
    logic                     opcode_add_imm_to_reg_mem;
    logic                     opcode_add_imm_to_acc;
    logic                     opcode_and_reg_to_reg_mem;
    logic                     opcode_and_reg_mem_to_reg;
    logic                     opcode_and_imm_to_reg_mem;
    logic                     opcode_and_imm_to_acc;
    logic                     opcode_arpl;
    logic                     opcode_bound;
    logic                     opcode_bsf;
    logic                     opcode_bsr;
    logic                     opcode_bswap;
    logic                     opcode_bt_imm;
    logic                     opcode_bt_reg;
    logic                     opcode_btc_imm;
    logic                     opcode_btc_reg;
    logic                     opcode_btr_imm;
    logic                     opcode_btr_reg;
    logic                     opcode_bts_imm;
    logic                     opcode_bts_reg;
    logic                     opcode_call_near_direct;
    logic                     opcode_call_near_indirect;
    logic                     opcode_call_far_direct;
    logic                     opcode_call_far_indirect;
    logic                     opcode_cbw;
    logic                     opcode_cdq;
    logic                     opcode_clc;
    logic                     opcode_cld;
    logic                     opcode_cli;
    logic                     opcode_clts;
    logic                     opcode_cmc;
    logic                     opcode_cmp_mem_reg;
    logic                     opcode_cmp_reg_mem;
    logic                     opcode_cmp_imm_reg_mem;
    logic                     opcode_cmp_imm_acc;
    logic                     opcode_cmps;
    logic                     opcode_cmpxchg;
    logic                     opcode_cpuid;
    logic                     opcode_cwd;
    logic                     opcode_cwde;
    logic                     opcode_daa;
    logic                     opcode_das;
    logic                     opcode_dec_reg_mem;
    logic                     opcode_dec_reg;
    logic                     opcode_div;
    logic                     opcode_hlt;
    logic                     opcode_idiv;
    logic                     opcode_imul_acc;
    logic                     opcode_imul_reg;
    logic                     opcode_imul_imm;
    logic                     opcode_in_fixed;
    logic                     opcode_in_var;
    logic                     opcode_inc_reg_mem;
    logic                     opcode_inc_reg;
    logic                     opcode_ins;
    logic                     opcode_str_w;
    logic                     opcode_int_n;
    logic                     opcode_int_3;
    logic                     opcode_int_4;
    logic                     opcode_invd;
    logic                     opcode_invlpg;
    logic                     opcode_invpcid;
    logic                     opcode_iret;
    logic                     opcode_jcc_short;
    logic                     opcode_jcc_near;
    logic                     opcode_jcxz;
    logic                     opcode_jmp_short;
    logic                     opcode_jmp_near_direct;
    logic                     opcode_jmp_near_indirect;
    logic                     opcode_jmp_far_direct;
    logic                     opcode_jmp_far_indirect;
    logic                     opcode_lahf;
    logic                     opcode_lar;
    logic                     opcode_lds;
    logic                     opcode_lea;
    logic                     opcode_enter;
    logic                     opcode_leave;
    logic                     opcode_les;
    logic                     opcode_lfs;
    logic                     opcode_lgdt;
    logic                     opcode_lgs;
    logic                     opcode_lidt;
    logic                     opcode_lldt;
    logic                     opcode_lmsw;
    logic                     opcode_lods;
    logic                     opcode_loop;
    logic                     opcode_loopz;
    logic                     opcode_loopnz;
    logic                     opcode_lsl;
    logic                     opcode_lss;
    logic                     opcode_ltr;
    logic                     opcode_mov_reg_to_reg_mem;
    logic                     opcode_mov_reg_mem_to_reg;
    logic                     opcode_mov_imm_to_reg_mem;
    logic                     opcode_mov_imm_to_reg;
    logic                     opcode_mov_mem_to_acc;
    logic                     opcode_mov_acc_to_mem;
    logic                     opcode_mov_cr_from_reg;
    logic                     opcode_mov_reg_from_cr;
    logic                     opcode_mov_dr_from_reg;
    logic                     opcode_mov_reg_from_dr;
    logic                     opcode_mov_tr_from_reg;
    logic                     opcode_mov_reg_from_tr;
    logic                     opcode_mov_reg_mem_to_sreg;
    logic                     opcode_mov_sreg_to_reg_mem;
    logic                     opcode_movbe_mem_reg;
    logic                     opcode_movbe_reg_mem;
    logic                     opcode_movs;
    logic                     opcode_movsx;
    logic                     opcode_movzx;
    logic                     opcode_mul;
    logic                     opcode_neg;
    logic                     opcode_nop;
    logic                     opcode_nop_multibyte;
    logic                     opcode_not;
    logic                     opcode_or_reg_to_reg_mem;
    logic                     opcode_or_reg_mem_to_reg;
    logic                     opcode_or_imm_to_reg_mem;
    logic                     opcode_or_imm_to_acc;
    logic                     opcode_out_fixed;
    logic                     opcode_out_var;
    logic                     opcode_outs;
    logic                     opcode_pop_reg_mem;
    logic                     opcode_pop_reg;
    logic                     opcode_pop_sreg_2;
    logic                     opcode_pop_sreg_3;
    logic                     opcode_popa;
    logic                     opcode_popf;
    logic                     opcode_push_reg_mem;
    logic                     opcode_push_reg;
    logic                     opcode_push_sreg_2;
    logic                     opcode_push_sreg_3;
    logic                     opcode_push_imm;
    logic                     opcode_pusha;
    logic                     opcode_pushf;
    logic                     opcode_rcl_1;
    logic                     opcode_rcl_cl;
    logic                     opcode_rcl_imm;
    logic                     opcode_rcr_1;
    logic                     opcode_rcr_cl;
    logic                     opcode_rcr_imm;
    logic                     opcode_rdmsr;
    logic                     opcode_rdpmc;
    logic                     opcode_rdtsc;
    logic                     opcode_rdtscp;
    logic                     opcode_ret_near;
    logic                     opcode_ret_near_imm;
    logic                     opcode_ret_far;
    logic                     opcode_ret_far_imm;
    logic                     opcode_rol_1;
    logic                     opcode_rol_cl;
    logic                     opcode_rol_imm;
    logic                     opcode_ror_1;
    logic                     opcode_ror_cl;
    logic                     opcode_ror_imm;
    logic                     opcode_rsm;
    logic                     opcode_sahf;
    logic                     opcode_sar_1;
    logic                     opcode_sar_cl;
    logic                     opcode_sar_imm;
    logic                     opcode_sbb_reg_to_reg_mem;
    logic                     opcode_sbb_reg_mem_to_reg;
    logic                     opcode_sbb_imm_to_reg_mem;
    logic                     opcode_sbb_imm_to_acc;
    logic                     opcode_scas;
    logic                     opcode_setcc;
    logic                     opcode_sgdt;
    logic                     opcode_shl_1;
    logic                     opcode_shl_cl;
    logic                     opcode_shl_imm;
    logic                     opcode_shld_imm;
    logic                     opcode_shld_cl;
    logic                     opcode_shr_1;
    logic                     opcode_shr_cl;
    logic                     opcode_shr_imm;
    logic                     opcode_shrd_imm;
    logic                     opcode_shrd_cl;
    logic                     opcode_sidt;
    logic                     opcode_sldt;
    logic                     opcode_smsw;
    logic                     opcode_stc;
    logic                     opcode_std;
    logic                     opcode_sti;
    logic                     opcode_stos;
    logic                     opcode_str;
    logic                     opcode_sub_reg_to_reg_mem;
    logic                     opcode_sub_reg_mem_to_reg;
    logic                     opcode_sub_imm_to_reg_mem;
    logic                     opcode_sub_imm_to_acc;
    logic                     opcode_test_reg_mem;
    logic                     opcode_test_imm_reg_mem;
    logic                     opcode_test_imm_acc;
    logic                     opcode_ud0;
    logic                     opcode_ud1;
    logic                     opcode_ud2;
    logic                     opcode_verr;
    logic                     opcode_verw;
    logic                     opcode_wait;
    logic                     opcode_wbinvd;
    logic                     opcode_wrmsr;
    logic                     opcode_xadd;
    logic                     opcode_xchg_reg_mem;
    logic                     opcode_xchg_acc;
    logic                     opcode_xlat;
    logic                     opcode_xor_reg_to_reg_mem;
    logic                     opcode_xor_reg_mem_to_reg;
    logic                     opcode_xor_imm_to_reg_mem;
    logic                     opcode_xor_imm_to_acc;
    logic                     opcode_x87_esc;
    logic                     x87_op_FLD_load_real;
    logic                     x87_op_FST_store_real;
    logic                     x87_op_FSTP_store_pop_real;
    logic                     x87_op_FILD_load_int;
    logic                     x87_op_FIST_store_int;
    logic                     x87_op_FISTP_store_pop_int;
    logic                     x87_op_FADD;
    logic                     x87_op_FMUL;
    logic                     x87_op_FCOM;
    logic                     x87_op_FCOMP;
    logic                     x87_op_FINIT;
    logic                     x87_op_FCLEX;
    logic                     x87_op_FSUB;
    logic                     x87_op_FSUBR;
    logic                     x87_op_FDIV;
    logic                     x87_op_FDIVR;
    logic                     x87_op_FLD_STi;
    logic                     x87_op_FXCH;
    logic                     x87_op_FST_STi;
    logic                     x87_op_is_memory;
    logic                     x87_any;
    logic [ 5: 0]             x87_exe_subop;
    logic [ 2: 0]             x87_sti;
    logic                     x87_mem_access;
    logic                     x87_is_store;
    logic                     x87_mem64;
    logic [ 1: 0]             x87_int_mem;
    logic                     opcode_mmx_any;
    logic                     opcode_mmx_emms;
    logic                     opcode_sse_any;
    logic                     opcode_ext_2byte;
    logic                     opcode_ext_modrm;
    logic                     opcode_ext_imm8;
    logic                     opcode_mmx_MOVQ_move_64_bit;
    logic                     opcode_mmx_MOVD_move_32_bit;
    logic                     opcode_mmx_PADDB_add_packed_8_bit;
    logic                     opcode_mmx_PADDW_add_packed_16_bit;
    logic                     opcode_mmx_PADDD_add_packed_32_bit;
    logic                     opcode_mmx_PADDQ_add_packed_64_bit;
    logic                     opcode_mmx_PSUBB_subtract_packed_8_bit;
    logic                     opcode_mmx_PSUBW_subtract_packed_16_bit;
    logic                     opcode_mmx_PSUBD_subtract_packed_32_bit;
    logic                     opcode_mmx_PSUBQ_subtract_packed_64_bit;
    logic                     opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation;
    logic                     opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation;
    logic                     opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation;
    logic                     opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation;
    logic                     opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation;
    logic                     opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation;
    logic                     opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation;
    logic                     opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation;
    logic                     opcode_mmx_PMULLW_multiply_packed_16_bit_low;
    logic                     opcode_mmx_PMULHW_multiply_packed_16_bit_high;
    logic                     opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit;
    logic                     opcode_mmx_PCMPEQB_compare_packed_8_bit_equal;
    logic                     opcode_mmx_PCMPEQW_compare_packed_16_bit_equal;
    logic                     opcode_mmx_PCMPEQD_compare_packed_32_bit_equal;
    logic                     opcode_mmx_PCMPGTB_compare_packed_8_bit_greater;
    logic                     opcode_mmx_PCMPGTW_compare_packed_16_bit_greater;
    logic                     opcode_mmx_PCMPGTD_compare_packed_32_bit_greater;
    logic                     opcode_mmx_PAND_bitwise_and;
    logic                     opcode_mmx_PANDN_bitwise_and_not;
    logic                     opcode_mmx_POR_bitwise_or;
    logic                     opcode_mmx_PXOR_bitwise_xor;
    logic                     opcode_mmx_PSLLW_shift_left_logical_packed_16_bit;
    logic                     opcode_mmx_PSLLD_shift_left_logical_packed_32_bit;
    logic                     opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit;
    logic                     opcode_mmx_PSRLW_shift_right_logical_packed_16_bit;
    logic                     opcode_mmx_PSRLD_shift_right_logical_packed_32_bit;
    logic                     opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit;
    logic                     opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit;
    logic                     opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit;
    logic                     opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm;
    logic                     opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm;
    logic                     opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm;
    logic                     opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm;
    logic                     opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm;
    logic                     opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm;
    logic                     opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm;
    logic                     opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm;
    logic                     opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8;
    logic                     opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16;
    logic                     opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8;
    logic                     opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16;
    logic                     opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32;
    logic                     opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64;
    logic                     opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16;
    logic                     opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32;
    logic                     opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64;
    logic                     opcode_sse_MOVAPS;
    logic                     opcode_sse_MOVUPS;
    logic                     opcode_sse_MOVSS;
    logic                     opcode_sse_MOVLPS;
    logic                     opcode_sse_MOVHPS;
    logic                     opcode_sse_MOVHLPS;
    logic                     opcode_sse_MOVLHPS;
    logic                     opcode_sse_MOVNTPS;
    logic                     opcode_sse_MOVMSKPS;
    logic                     opcode_sse_ADDPS;
    logic                     opcode_sse_ADDSS;
    logic                     opcode_sse_SUBPS;
    logic                     opcode_sse_SUBSS;
    logic                     opcode_sse_MULPS;
    logic                     opcode_sse_MULSS;
    logic                     opcode_sse_DIVPS;
    logic                     opcode_sse_DIVSS;
    logic                     opcode_sse_SQRTPS;
    logic                     opcode_sse_SQRTSS;
    logic                     opcode_sse_RCPPS;
    logic                     opcode_sse_RCPSS;
    logic                     opcode_sse_RSQRTPS;
    logic                     opcode_sse_RSQRTSS;
    logic                     opcode_sse_MAXPS;
    logic                     opcode_sse_MAXSS;
    logic                     opcode_sse_MINPS;
    logic                     opcode_sse_MINSS;
    logic                     opcode_sse_CMPPS;
    logic                     opcode_sse_CMPSS;
    logic                     opcode_sse_COMISS;
    logic                     opcode_sse_UCOMISS;
    logic                     opcode_sse_ANDPS;
    logic                     opcode_sse_ANDNPS;
    logic                     opcode_sse_ORPS;
    logic                     opcode_sse_XORPS;
    logic                     opcode_sse_UNPCKLPS;
    logic                     opcode_sse_UNPCKHPS;
    logic                     opcode_sse_SHUFPS;
    logic                     opcode_sse_CVTPI2PS;
    logic                     opcode_sse_CVTSI2SS;
    logic                     opcode_sse_CVTTPS2PI;
    logic                     opcode_sse_CVTTSS2SI;
    logic                     opcode_sse_CVTPS2PI;
    logic                     opcode_sse_CVTSS2SI;
    logic                     opcode_sse_PAVGB;
    logic                     opcode_sse_PAVGW;
    logic                     opcode_sse_PEXTRW;
    logic                     opcode_sse_PINSRW;
    logic                     opcode_sse_PMINUB;
    logic                     opcode_sse_PMINSW;
    logic                     opcode_sse_PMAXUB;
    logic                     opcode_sse_PMAXSW;
    logic                     opcode_sse_PMOVMSKB;
    logic                     opcode_sse_PMULHUW;
    logic                     opcode_sse_PSADBW;
    logic                     opcode_sse_MASKMOVQ;
    logic                     opcode_sse_PSHUFW;
    logic                     opcode_sse_MOVNTQ;
    logic                     opcode_sse_SFENCE;
    logic                     opcode_sse_LDMXCSR;
    logic                     opcode_sse_STMXCSR;
    logic                     opcode_sse_PREFETCHNTA;
    logic                     opcode_sse_PREFETCHT0;
    logic                     opcode_sse_PREFETCHT1;
    logic                     opcode_sse_PREFETCHT2;
    logic                     opcode_x86_CMOVcc_conditional_move;
    logic                     opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes;
    logic                     opcode_x86_SYSENTER_fast_system_call;
    logic                     opcode_x86_SYSEXIT_fast_system_return;
    logic                     opcode_x86_FXSAVE_save_FPU_SSE_state;
    logic                     opcode_x86_FXRSTOR_restore_FPU_SSE_state;

    // ============================================================
    // Operand module outputs
    // ============================================================
    logic [ 3: 0]             operand_tttn;
    logic [ 2: 0]             operand_eee;
    logic                     operand_base_reg_valid;
    logic [ 2: 0]             operand_base_reg_index;
    logic                     operand_index_reg_valid;
    logic [ 2: 0]             operand_index_reg_index;
    logic [ 2: 0]             operand_rm;
    logic                     operand_modrm_present;
    logic                     operand_field_gpr_valid;
    logic [ 2: 0]             operand_field_gpr_index;
    logic [ 2: 0]             operand_seg_reg_index_addr;
    logic [ 2: 0]             operand_target_sreg_index;
    logic [ 1: 0]             operand_scale;
    logic [ 1: 0]             operand_mod;
    logic [ 2: 0]             operand_gpr_bit_width;
    logic [31: 0]             operand_disp_value;
    logic [31: 0]             operand_imm_value;
    logic [ 3: 0]             operand_consume_byte_count;
    logic                     operand_decode_error;
    logic                     operand_opcode_byte_1;
    logic                     operand_opcode_byte_2;
    logic                     operand_opcode_byte_3;

    // ============================================================
    // Internal control signals
    // ============================================================
    logic [ 3: 0]             prefix_byte_count;
    logic [ 3: 0]             opcode_byte_count;
    logic [ 3: 0]             total_byte_count;
    logic                     can_start_decode;
    logic                     decode_stages_idle;
    logic                     pipeline_stall;
    logic                     can_fire_to_uop;

    // ============================================================
    // Prefix byte count calculation
    // ============================================================
    always_comb begin
        unique case (1'b1)
            prefix_consume_bytes_prefix_1: prefix_byte_count = 4'd1;
            prefix_consume_bytes_prefix_2: prefix_byte_count = 4'd2;
            prefix_consume_bytes_prefix_3: prefix_byte_count = 4'd3;
            prefix_consume_bytes_prefix_4: prefix_byte_count = 4'd4;
            default:                     prefix_byte_count = 4'd0;
        endcase
    end

    // ============================================================
    // Opcode byte count (1/2/3 from operand field classification)
    // ============================================================
    assign opcode_byte_count = operand_opcode_byte_3 ? 4'd3 :
                               operand_opcode_byte_2 ? 4'd2 :
                               4'd1;

    // ============================================================
    // Total byte count calculation
    // ============================================================
    assign total_byte_count = stage1_prefix_bytes_r + opcode_byte_count + operand_consume_byte_count;

    // ============================================================
    // Control signals
    // ============================================================
    assign decode_stages_idle = ~stage1_valid_r & ~stage2_valid_r & ~stage3_valid_r;
    assign can_start_decode   = i_ifu_instruction_valid & decode_stages_idle;
    assign pipeline_stall   = ~i_uop_stage2_ready;
    // Fire only in READY so o_uop_stage2_valid is high in the same cycle (avoids
    // IFU consume while dec_to_uop still sees stage2_valid=0 → NOP uop).
    assign can_fire_to_uop     = (state_r == LP_STATE_READY) & stage3_valid_r &
                                 i_uop_stage2_ready & ~i_uop_flush & ~i_dec_stall;

    // ============================================================
    // FSM next state logic
    // ============================================================
    always_comb begin
        state_n                       = state_r;
        stage1_valid_n                = stage1_valid_r;
        stage2_valid_n                = stage2_valid_r;
        stage3_valid_n                = stage3_valid_r;
        stage1_error_n                = stage1_error_r;
        stage2_error_n                = stage2_error_r;
        stage3_error_n                = stage3_error_r;
        stage1_prefix_bytes_n         = stage1_prefix_bytes_r;
        stage2_prefix_bytes_n         = stage2_prefix_bytes_r;
        stage2_opcode_bytes_n         = stage2_opcode_bytes_r;
        stage2_group_3_operand_size_n = stage2_group_3_operand_size_r;
        stage2_group_4_address_size_n = stage2_group_4_address_size_r;
        stage3_total_bytes_n          = stage3_total_bytes_r;

        if (i_uop_flush) begin
            state_n        = LP_STATE_IDLE;
            stage1_valid_n = 1'b0;
            stage2_valid_n = 1'b0;
            stage3_valid_n = 1'b0;
            stage1_error_n = 1'b0;
            stage2_error_n = 1'b0;
            stage3_error_n = 1'b0;
        end else if (~pipeline_stall) begin
            unique case (state_r)
                LP_STATE_IDLE: begin
                    if (can_start_decode) begin
                        state_n               = LP_STATE_DECODE_PREFIX;
                        stage1_valid_n        = 1'b1;
                        stage1_prefix_bytes_n = prefix_byte_count;
                        stage1_error_n        = prefix_error;
                    end
                end

                LP_STATE_DECODE_PREFIX: begin
                    state_n                       = LP_STATE_DECODE_OPCODE;
                    stage2_valid_n                = 1'b1;
                    stage2_prefix_bytes_n         = stage1_prefix_bytes_r;
                    stage2_opcode_bytes_n         = opcode_byte_count;
                    stage2_group_3_operand_size_n = stage1_group_3_operand_size_r;
                    stage2_group_4_address_size_n = stage1_group_4_address_size_r;
                    stage2_error_n                = stage1_error_r;
                    stage1_valid_n                = 1'b0;
                end

                LP_STATE_DECODE_OPCODE: begin
                    state_n              = LP_STATE_DECODE_OPERAND;
                    stage3_valid_n       = 1'b1;
                    stage3_total_bytes_n = total_byte_count;
                    stage3_error_n       = stage2_error_r | operand_decode_error;
                    stage2_valid_n       = 1'b0;
                end

                LP_STATE_DECODE_OPERAND: begin
                    state_n = LP_STATE_READY;
                end

                LP_STATE_READY: begin
                    if (can_fire_to_uop) begin
                        state_n        = LP_STATE_IDLE;
                        stage3_valid_n = 1'b0;
                    end
                end

                default: begin
                    state_n = LP_STATE_IDLE;
                end
            endcase
        end
    end

    // ============================================================
    // Pipeline register updates
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state_r                       <= LP_STATE_IDLE;
            stage1_valid_r                <= 1'b0;
            stage2_valid_r                <= 1'b0;
            stage3_valid_r                <= 1'b0;
            stage1_error_r                <= 1'b0;
            stage2_error_r                <= 1'b0;
            stage3_error_r                <= 1'b0;
            stage1_prefix_bytes_r         <= 4'd0;
            stage2_prefix_bytes_r         <= 4'd0;
            stage2_opcode_bytes_r         <= 4'd0;
            stage2_group_3_operand_size_r <= 1'b0;
            stage2_group_4_address_size_r <= 1'b0;
            stage3_total_bytes_r          <= 4'd0;
            stage1_group_3_operand_size_r <= 1'b0;
            stage1_group_4_address_size_r <= 1'b0;
        end else begin
            state_r                       <= state_n;
            stage1_valid_r                <= stage1_valid_n;
            stage2_valid_r                <= stage2_valid_n;
            stage3_valid_r                <= stage3_valid_n;
            stage1_error_r                <= stage1_error_n;
            stage2_error_r                <= stage2_error_n;
            stage3_error_r                <= stage3_error_n;
            stage1_prefix_bytes_r         <= stage1_prefix_bytes_n;
            stage2_prefix_bytes_r         <= stage2_prefix_bytes_n;
            stage2_opcode_bytes_r         <= stage2_opcode_bytes_n;
            stage2_group_3_operand_size_r <= stage2_group_3_operand_size_n;
            stage2_group_4_address_size_r <= stage2_group_4_address_size_n;
            stage3_total_bytes_r          <= stage3_total_bytes_n;
            stage1_group_3_operand_size_r <= stage1_group_3_operand_size_n;
            stage1_group_4_address_size_r <= stage1_group_4_address_size_n;
        end
    end

    // ============================================================
    // Prefix module outputs to stage 1 registers
    // ============================================================
    always_comb begin
        stage1_group_3_operand_size_n = prefix_group_3_operand_size;
        stage1_group_4_address_size_n = prefix_group_4_address_size;
    end

    // ============================================================
    // IFU handshake outputs
    // ============================================================
    assign o_ifu_dec_ready         = (state_r == LP_STATE_IDLE);
    assign o_ifu_dec_fire          = can_fire_to_uop;
    assign o_ifu_dec_consume_bytes = stage3_total_bytes_r;
    assign o_ifu_dec_error         = stage3_error_r;

    // ============================================================
    // UOP handshake outputs
    // ============================================================
    assign o_uop_stage2_valid          = (state_r == LP_STATE_READY);

    // ============================================================
    // Opcode outputs to UOP stage
    // ============================================================
    assign o_opcode_aaa                 = opcode_aaa;
    assign o_opcode_aad                 = opcode_aad;
    assign o_opcode_aam                 = opcode_aam;
    assign o_opcode_aas                 = opcode_aas;
    assign o_opcode_adc_reg_to_reg_mem  = opcode_adc_reg_to_reg_mem;
    assign o_opcode_adc_reg_mem_to_reg  = opcode_adc_reg_mem_to_reg;
    assign o_opcode_adc_imm_to_reg_mem  = opcode_adc_imm_to_reg_mem;
    assign o_opcode_adc_imm_to_acc      = opcode_adc_imm_to_acc;
    assign o_opcode_add_reg_to_reg_mem  = opcode_add_reg_to_reg_mem;
    assign o_opcode_add_reg_mem_to_reg  = opcode_add_reg_mem_to_reg;
    assign o_opcode_add_imm_to_reg_mem  = opcode_add_imm_to_reg_mem;
    assign o_opcode_add_imm_to_acc      = opcode_add_imm_to_acc;
    assign o_opcode_and_reg_to_reg_mem  = opcode_and_reg_to_reg_mem;
    assign o_opcode_and_reg_mem_to_reg  = opcode_and_reg_mem_to_reg;
    assign o_opcode_and_imm_to_reg_mem  = opcode_and_imm_to_reg_mem;
    assign o_opcode_and_imm_to_acc      = opcode_and_imm_to_acc;
    assign o_opcode_arpl                = opcode_arpl;
    assign o_opcode_bound               = opcode_bound;
    assign o_opcode_bsf                 = opcode_bsf;
    assign o_opcode_bsr                 = opcode_bsr;
    assign o_opcode_bswap               = opcode_bswap;
    assign o_opcode_bt_imm              = opcode_bt_imm;
    assign o_opcode_bt_reg              = opcode_bt_reg;
    assign o_opcode_btc_imm             = opcode_btc_imm;
    assign o_opcode_btc_reg             = opcode_btc_reg;
    assign o_opcode_btr_imm             = opcode_btr_imm;
    assign o_opcode_btr_reg             = opcode_btr_reg;
    assign o_opcode_bts_imm             = opcode_bts_imm;
    assign o_opcode_bts_reg             = opcode_bts_reg;
    assign o_opcode_call_near_direct    = opcode_call_near_direct;
    assign o_opcode_call_near_indirect  = opcode_call_near_indirect;
    assign o_opcode_call_far_direct     = opcode_call_far_direct;
    assign o_opcode_call_far_indirect   = opcode_call_far_indirect;
    assign o_opcode_cbw                 = opcode_cbw;
    assign o_opcode_cdq                 = opcode_cdq;
    assign o_opcode_clc                 = opcode_clc;
    assign o_opcode_cld                 = opcode_cld;
    assign o_opcode_cli                 = opcode_cli;
    assign o_opcode_clts                = opcode_clts;
    assign o_opcode_cmc                 = opcode_cmc;
    assign o_opcode_cmp_mem_reg         = opcode_cmp_mem_reg;
    assign o_opcode_cmp_reg_mem         = opcode_cmp_reg_mem;
    assign o_opcode_cmp_imm_reg_mem     = opcode_cmp_imm_reg_mem;
    assign o_opcode_cmp_imm_acc         = opcode_cmp_imm_acc;
    assign o_opcode_cmps                = opcode_cmps;
    assign o_opcode_cmpxchg             = opcode_cmpxchg;
    assign o_opcode_cpuid               = opcode_cpuid;
    assign o_opcode_cwd                 = opcode_cwd;
    assign o_opcode_cwde                = opcode_cwde;
    assign o_opcode_daa                 = opcode_daa;
    assign o_opcode_das                 = opcode_das;
    assign o_opcode_dec_reg_mem         = opcode_dec_reg_mem;
    assign o_opcode_dec_reg             = opcode_dec_reg;
    assign o_opcode_div                 = opcode_div;
    assign o_opcode_hlt                 = opcode_hlt;
    assign o_opcode_idiv                = opcode_idiv;
    assign o_opcode_imul_acc            = opcode_imul_acc;
    assign o_opcode_imul_reg            = opcode_imul_reg;
    assign o_opcode_imul_imm            = opcode_imul_imm;
    assign o_opcode_in_fixed            = opcode_in_fixed;
    assign o_opcode_in_var              = opcode_in_var;
    assign o_opcode_inc_reg_mem         = opcode_inc_reg_mem;
    assign o_opcode_inc_reg             = opcode_inc_reg;
    assign o_opcode_ins                 = opcode_ins;
    assign o_opcode_str_w               = opcode_str_w;
    assign o_opcode_int_n               = opcode_int_n;
    assign o_opcode_int_3               = opcode_int_3;
    assign o_opcode_int_4               = opcode_int_4;
    assign o_opcode_invd                = opcode_invd;
    assign o_opcode_invlpg              = opcode_invlpg;
    assign o_opcode_invpcid             = opcode_invpcid;
    assign o_opcode_iret                = opcode_iret;
    assign o_opcode_jcc_short           = opcode_jcc_short;
    assign o_opcode_jcc_near            = opcode_jcc_near;
    assign o_opcode_jcxz                = opcode_jcxz;
    assign o_opcode_jmp_short           = opcode_jmp_short;
    assign o_opcode_jmp_near_direct     = opcode_jmp_near_direct;
    assign o_opcode_jmp_near_indirect   = opcode_jmp_near_indirect;
    assign o_opcode_jmp_far_direct      = opcode_jmp_far_direct;
    assign o_opcode_jmp_far_indirect    = opcode_jmp_far_indirect;
    assign o_opcode_lahf                = opcode_lahf;
    assign o_opcode_lar                 = opcode_lar;
    assign o_opcode_lds                 = opcode_lds;
    assign o_opcode_lea                 = opcode_lea;
    assign o_opcode_enter               = opcode_enter;
    assign o_opcode_leave               = opcode_leave;
    assign o_opcode_les                 = opcode_les;
    assign o_opcode_lfs                 = opcode_lfs;
    assign o_opcode_lgdt                = opcode_lgdt;
    assign o_opcode_lgs                 = opcode_lgs;
    assign o_opcode_lidt                = opcode_lidt;
    assign o_opcode_lldt                = opcode_lldt;
    assign o_opcode_lmsw                = opcode_lmsw;
    assign o_opcode_lods                = opcode_lods;
    assign o_opcode_loop                = opcode_loop;
    assign o_opcode_loopz               = opcode_loopz;
    assign o_opcode_loopnz              = opcode_loopnz;
    assign o_opcode_lsl                 = opcode_lsl;
    assign o_opcode_lss                 = opcode_lss;
    assign o_opcode_ltr                 = opcode_ltr;
    assign o_opcode_mov_reg_to_reg_mem  = opcode_mov_reg_to_reg_mem;
    assign o_opcode_mov_reg_mem_to_reg  = opcode_mov_reg_mem_to_reg;
    assign o_opcode_mov_imm_to_reg_mem  = opcode_mov_imm_to_reg_mem;
    assign o_opcode_mov_imm_to_reg      = opcode_mov_imm_to_reg;
    assign o_opcode_mov_mem_to_acc      = opcode_mov_mem_to_acc;
    assign o_opcode_mov_acc_to_mem      = opcode_mov_acc_to_mem;
    assign o_opcode_mov_cr_from_reg     = opcode_mov_cr_from_reg;
    assign o_opcode_mov_reg_from_cr     = opcode_mov_reg_from_cr;
    assign o_opcode_mov_dr_from_reg     = opcode_mov_dr_from_reg;
    assign o_opcode_mov_reg_from_dr     = opcode_mov_reg_from_dr;
    assign o_opcode_mov_tr_from_reg     = opcode_mov_tr_from_reg;
    assign o_opcode_mov_reg_from_tr     = opcode_mov_reg_from_tr;
    assign o_opcode_mov_reg_mem_to_sreg = opcode_mov_reg_mem_to_sreg;
    assign o_opcode_mov_sreg_to_reg_mem = opcode_mov_sreg_to_reg_mem;
    assign o_opcode_movbe_mem_reg       = opcode_movbe_mem_reg;
    assign o_opcode_movbe_reg_mem       = opcode_movbe_reg_mem;
    assign o_opcode_movs                = opcode_movs;
    assign o_opcode_movsx               = opcode_movsx;
    assign o_opcode_movzx               = opcode_movzx;
    assign o_opcode_mul                 = opcode_mul;
    assign o_opcode_neg                 = opcode_neg;
    assign o_opcode_nop                 = opcode_nop;
    assign o_opcode_nop_multibyte       = opcode_nop_multibyte;
    assign o_opcode_not                 = opcode_not;
    assign o_opcode_or_reg_to_reg_mem   = opcode_or_reg_to_reg_mem;
    assign o_opcode_or_reg_mem_to_reg   = opcode_or_reg_mem_to_reg;
    assign o_opcode_or_imm_to_reg_mem   = opcode_or_imm_to_reg_mem;
    assign o_opcode_or_imm_to_acc       = opcode_or_imm_to_acc;
    assign o_opcode_out_fixed           = opcode_out_fixed;
    assign o_opcode_out_var             = opcode_out_var;
    assign o_opcode_outs                = opcode_outs;
    assign o_opcode_pop_reg_mem         = opcode_pop_reg_mem;
    assign o_opcode_pop_reg             = opcode_pop_reg;
    assign o_opcode_pop_sreg_2          = opcode_pop_sreg_2;
    assign o_opcode_pop_sreg_3          = opcode_pop_sreg_3;
    assign o_opcode_popa                = opcode_popa;
    assign o_opcode_popf                = opcode_popf;
    assign o_opcode_push_reg_mem        = opcode_push_reg_mem;
    assign o_opcode_push_reg            = opcode_push_reg;
    assign o_opcode_push_sreg_2         = opcode_push_sreg_2;
    assign o_opcode_push_sreg_3         = opcode_push_sreg_3;
    assign o_opcode_push_imm            = opcode_push_imm;
    assign o_opcode_pusha               = opcode_pusha;
    assign o_opcode_pushf               = opcode_pushf;
    assign o_opcode_rcl_1               = opcode_rcl_1;
    assign o_opcode_rcl_cl              = opcode_rcl_cl;
    assign o_opcode_rcl_imm             = opcode_rcl_imm;
    assign o_opcode_rcr_1               = opcode_rcr_1;
    assign o_opcode_rcr_cl              = opcode_rcr_cl;
    assign o_opcode_rcr_imm             = opcode_rcr_imm;
    assign o_opcode_rdmsr               = opcode_rdmsr;
    assign o_opcode_rdpmc               = opcode_rdpmc;
    assign o_opcode_rdtsc               = opcode_rdtsc;
    assign o_opcode_rdtscp              = opcode_rdtscp;
    assign o_opcode_ret_near            = opcode_ret_near;
    assign o_opcode_ret_near_imm        = opcode_ret_near_imm;
    assign o_opcode_ret_far             = opcode_ret_far;
    assign o_opcode_ret_far_imm         = opcode_ret_far_imm;
    assign o_opcode_rol_1               = opcode_rol_1;
    assign o_opcode_rol_cl              = opcode_rol_cl;
    assign o_opcode_rol_imm             = opcode_rol_imm;
    assign o_opcode_ror_1               = opcode_ror_1;
    assign o_opcode_ror_cl              = opcode_ror_cl;
    assign o_opcode_ror_imm             = opcode_ror_imm;
    assign o_opcode_rsm                 = opcode_rsm;
    assign o_opcode_sahf                = opcode_sahf;
    assign o_opcode_sar_1               = opcode_sar_1;
    assign o_opcode_sar_cl              = opcode_sar_cl;
    assign o_opcode_sar_imm             = opcode_sar_imm;
    assign o_opcode_sbb_reg_to_reg_mem  = opcode_sbb_reg_to_reg_mem;
    assign o_opcode_sbb_reg_mem_to_reg  = opcode_sbb_reg_mem_to_reg;
    assign o_opcode_sbb_imm_to_reg_mem  = opcode_sbb_imm_to_reg_mem;
    assign o_opcode_sbb_imm_to_acc      = opcode_sbb_imm_to_acc;
    assign o_opcode_scas                = opcode_scas;
    assign o_opcode_setcc               = opcode_setcc;
    assign o_opcode_sgdt                = opcode_sgdt;
    assign o_opcode_shl_1               = opcode_shl_1;
    assign o_opcode_shl_cl              = opcode_shl_cl;
    assign o_opcode_shl_imm             = opcode_shl_imm;
    assign o_opcode_shld_imm            = opcode_shld_imm;
    assign o_opcode_shld_cl             = opcode_shld_cl;
    assign o_opcode_shr_1               = opcode_shr_1;
    assign o_opcode_shr_cl              = opcode_shr_cl;
    assign o_opcode_shr_imm             = opcode_shr_imm;
    assign o_opcode_shrd_imm            = opcode_shrd_imm;
    assign o_opcode_shrd_cl             = opcode_shrd_cl;
    assign o_opcode_sidt                = opcode_sidt;
    assign o_opcode_sldt                = opcode_sldt;
    assign o_opcode_smsw                = opcode_smsw;
    assign o_opcode_stc                 = opcode_stc;
    assign o_opcode_std                 = opcode_std;
    assign o_opcode_sti                 = opcode_sti;
    assign o_opcode_stos                = opcode_stos;
    assign o_opcode_str                 = opcode_str;
    assign o_opcode_sub_reg_to_reg_mem  = opcode_sub_reg_to_reg_mem;
    assign o_opcode_sub_reg_mem_to_reg  = opcode_sub_reg_mem_to_reg;
    assign o_opcode_sub_imm_to_reg_mem  = opcode_sub_imm_to_reg_mem;
    assign o_opcode_sub_imm_to_acc      = opcode_sub_imm_to_acc;
    assign o_opcode_test_reg_mem        = opcode_test_reg_mem;
    assign o_opcode_test_imm_reg_mem    = opcode_test_imm_reg_mem;
    assign o_opcode_test_imm_acc        = opcode_test_imm_acc;
    assign o_opcode_ud0                 = opcode_ud0;
    assign o_opcode_ud1                 = opcode_ud1;
    assign o_opcode_ud2                 = opcode_ud2;
    assign o_opcode_verr                = opcode_verr;
    assign o_opcode_verw                = opcode_verw;
    assign o_opcode_wait                = opcode_wait;
    assign o_opcode_wbinvd              = opcode_wbinvd;
    assign o_opcode_wrmsr               = opcode_wrmsr;
    assign o_opcode_xadd                = opcode_xadd;
    assign o_opcode_xchg_reg_mem        = opcode_xchg_reg_mem;
    assign o_opcode_xchg_acc            = opcode_xchg_acc;
    assign o_opcode_xlat                = opcode_xlat;
    assign o_opcode_xor_reg_to_reg_mem  = opcode_xor_reg_to_reg_mem;
    assign o_opcode_xor_reg_mem_to_reg  = opcode_xor_reg_mem_to_reg;
    assign o_opcode_xor_imm_to_reg_mem  = opcode_xor_imm_to_reg_mem;
    assign o_opcode_xor_imm_to_acc      = opcode_xor_imm_to_acc;
    assign o_opcode_x87_esc             = opcode_x87_esc;
    logic [ 3: 0][ 7: 0] opcode_instruction_bytes;
    logic x87_fldcw;
    logic x87_fnstcw;
    logic x87_fnstsw_mem;
    logic x87_fnstsw_ax;
    logic x87_special_valid;
    logic [5: 0] x87_special_subop;
    always_comb begin
        x87_special_valid = 1'b1;
        unique case ({opcode_instruction_bytes[0], opcode_instruction_bytes[1]})
            16'hd9e0: x87_special_subop = `EXE_X87_FCHS;
            16'hd9e1: x87_special_subop = `EXE_X87_FABS;
            16'hd9e4: x87_special_subop = `EXE_X87_FTST;
            16'hd9e8: x87_special_subop = `EXE_X87_FLD1;
            16'hd9e9: x87_special_subop = `EXE_X87_FLDL2T;
            16'hd9ea: x87_special_subop = `EXE_X87_FLDL2E;
            16'hd9eb: x87_special_subop = `EXE_X87_FLDPI;
            16'hd9ec: x87_special_subop = `EXE_X87_FLDLG2;
            16'hd9ed: x87_special_subop = `EXE_X87_FLDLN2;
            16'hd9ee: x87_special_subop = `EXE_X87_FLDZ;
            16'hd9f6: x87_special_subop = `EXE_X87_FDECSTP;
            16'hd9f7: x87_special_subop = `EXE_X87_FINCSTP;
            default: begin
                x87_special_valid = 1'b0;
                x87_special_subop = `EXE_X87_NOP;
            end
        endcase
        if ((opcode_instruction_bytes[0] == 8'hDC ||
             opcode_instruction_bytes[0] == 8'hDE) &&
            opcode_instruction_bytes[1][7: 6] == 2'b11) begin
            x87_special_valid = 1'b1;
            case (opcode_instruction_bytes[1][5: 3])
                3'b000: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FADDP : `EXE_X87_FADD_STI;
                3'b001: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FMULP : `EXE_X87_FMUL_STI;
                3'b100: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FSUBRP : `EXE_X87_FSUBR_STI;
                3'b101: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FSUBP : `EXE_X87_FSUB_STI;
                3'b110: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FDIVRP : `EXE_X87_FDIVR_STI;
                3'b111: x87_special_subop = opcode_instruction_bytes[0] == 8'hDE ?
                                            `EXE_X87_FDIVP : `EXE_X87_FDIV_STI;
                default: begin
                    x87_special_valid = 1'b0;
                    x87_special_subop = `EXE_X87_NOP;
                end
            endcase
        end
        if ({opcode_instruction_bytes[0], opcode_instruction_bytes[1]} == 16'hd9d0) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FNOP;
        end else if (opcode_instruction_bytes[0] == 8'hDD &&
                     opcode_instruction_bytes[1][7: 3] == 5'b11011) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FSTP;
        end else if (opcode_instruction_bytes[0] == 8'hDD &&
            opcode_instruction_bytes[1][7: 3] == 5'b11000) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FFREE;
        end else if (opcode_instruction_bytes[0] == 8'hDD &&
            opcode_instruction_bytes[1][7: 3] == 5'b11100) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FUCOM;
        end else if (opcode_instruction_bytes[0] == 8'hDD &&
                     opcode_instruction_bytes[1][7: 3] == 5'b11101) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FUCOMP;
        end else if ({opcode_instruction_bytes[0], opcode_instruction_bytes[1]} == 16'hded9) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FCOMPP;
        end else if ({opcode_instruction_bytes[0], opcode_instruction_bytes[1]} == 16'hdae9) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_FUCOMPP;
        end else if ((opcode_instruction_bytes[0] == 8'hDB || opcode_instruction_bytes[0] == 8'hDF) &&
                     opcode_instruction_bytes[1][7: 3] == 5'b11110) begin
            x87_special_valid = 1'b1;
            x87_special_subop = opcode_instruction_bytes[0] == 8'hDF ?
                                `EXE_X87_FCOMIP : `EXE_X87_FCOMI;
        end else if ((opcode_instruction_bytes[0] == 8'hDB || opcode_instruction_bytes[0] == 8'hDF) &&
                     opcode_instruction_bytes[1][7: 3] == 5'b11101) begin
            x87_special_valid = 1'b1;
            x87_special_subop = opcode_instruction_bytes[0] == 8'hDF ?
                                `EXE_X87_FUCOMIP : `EXE_X87_FUCOMI;
        end
        if (x87_mem64 || (|x87_int_mem)) begin
            x87_special_valid = 1'b1;
            x87_special_subop = `EXE_X87_NOP;
            if (opcode_instruction_bytes[0] == 8'hDC || (|x87_int_mem)) begin
                case (opcode_instruction_bytes[1][5: 3])
                    3'b000: x87_special_subop = `EXE_X87_FADD;
                    3'b001: x87_special_subop = `EXE_X87_FMUL;
                    3'b010: x87_special_subop = `EXE_X87_FCOM;
                    3'b011: x87_special_subop = `EXE_X87_FCOMP;
                    3'b100: x87_special_subop = `EXE_X87_FSUB;
                    3'b101: x87_special_subop = `EXE_X87_FSUBR;
                    3'b110: x87_special_subop = `EXE_X87_FDIV;
                    3'b111: x87_special_subop = `EXE_X87_FDIVR;
                endcase
            end else if (opcode_instruction_bytes[0] == 8'hDD) begin
                case (opcode_instruction_bytes[1][5: 3])
                    3'b000: x87_special_subop = `EXE_X87_FLD;
                    3'b010: x87_special_subop = `EXE_X87_FST;
                    default: x87_special_subop = `EXE_X87_FSTP;
                endcase
            end else if (opcode_instruction_bytes[0] == 8'hDB) begin
                x87_special_subop = opcode_instruction_bytes[1][5: 3] == 3'b101 ?
                                    `EXE_X87_FLD80 : `EXE_X87_FSTP80;
            end else begin
                x87_special_subop = opcode_instruction_bytes[1][5: 3] == 3'b101 ?
                                    `EXE_X87_FILD : `EXE_X87_FISTP;
            end
        end
    end
    assign x87_fldcw     = opcode_instruction_bytes[0] == 8'hD9 &&
                           opcode_instruction_bytes[1][7: 6] != 2'b11 &&
                           opcode_instruction_bytes[1][5: 3] == 3'b101;
    assign x87_fnstcw    = opcode_instruction_bytes[0] == 8'hD9 &&
                           opcode_instruction_bytes[1][7: 6] != 2'b11 &&
                           opcode_instruction_bytes[1][5: 3] == 3'b111;
    assign x87_fnstsw_mem = opcode_instruction_bytes[0] == 8'hDD &&
                            opcode_instruction_bytes[1][7: 6] != 2'b11 &&
                            opcode_instruction_bytes[1][5: 3] == 3'b111;
    assign x87_fnstsw_ax = opcode_instruction_bytes[0] == 8'hDF &&
                           opcode_instruction_bytes[1] == 8'hE0;
    assign o_x87_exe_subop              = x87_special_valid ? x87_special_subop :
                                         x87_fldcw ? `EXE_X87_FLDCW :
                                         x87_fnstcw ? `EXE_X87_FSTCW :
                                         (x87_fnstsw_mem || x87_fnstsw_ax) ? `EXE_X87_FSTSW :
                                         (opcode_instruction_bytes[0] == 8'hDF) ?
                                         ((x87_exe_subop == `EXE_X87_FILD) ? `EXE_X87_FILD16 :
                                          (x87_exe_subop == `EXE_X87_FIST) ? `EXE_X87_FIST16 :
                                          (x87_exe_subop == `EXE_X87_FISTP) ? `EXE_X87_FISTP16 :
                                          x87_exe_subop) : x87_exe_subop;
    assign o_x87_sti                    = x87_sti;
    assign x87_mem64 = opcode_instruction_bytes[1][7: 6] != 2'b11 &&
                       ((opcode_instruction_bytes[0] == 8'hDC) ||
                        (opcode_instruction_bytes[0] == 8'hDD &&
                         (opcode_instruction_bytes[1][5: 3] == 3'b000 ||
                          opcode_instruction_bytes[1][5: 3] == 3'b010 ||
                          opcode_instruction_bytes[1][5: 3] == 3'b011)) ||
                        (opcode_instruction_bytes[0] == 8'hDF &&
                         (opcode_instruction_bytes[1][5: 3] == 3'b101 ||
                          opcode_instruction_bytes[1][5: 3] == 3'b111)) ||
                        (opcode_instruction_bytes[0] == 8'hDB &&
                         (opcode_instruction_bytes[1][5: 3] == 3'b101 ||
                          opcode_instruction_bytes[1][5: 3] == 3'b111)));
    assign o_x87_mem64                  = x87_mem64;
    assign x87_int_mem = (opcode_instruction_bytes[1][7: 6] != 2'b11) ?
                         (opcode_instruction_bytes[0] == 8'hDA ? 2'b10 :
                          opcode_instruction_bytes[0] == 8'hDE ? 2'b01 : 2'b00) : 2'b00;
    assign o_x87_int_mem                = x87_int_mem;
    assign o_x87_opcode                 = {opcode_instruction_bytes[0][2: 0], opcode_instruction_bytes[1]};
    assign o_x87_mem_access             = x87_mem_access || x87_fldcw || x87_fnstcw ||
                                          x87_fnstsw_mem || x87_mem64 || (|x87_int_mem);
    assign o_x87_is_store               = x87_is_store || x87_fnstcw || x87_fnstsw_mem ||
                                          (x87_mem64 && ((opcode_instruction_bytes[0] == 8'hDD &&
                                           opcode_instruction_bytes[1][5: 3] != 3'b000) ||
                                           (opcode_instruction_bytes[0] == 8'hDF &&
                                            opcode_instruction_bytes[1][5: 3] == 3'b111) ||
                                           (opcode_instruction_bytes[0] == 8'hDB &&
                                            opcode_instruction_bytes[1][5: 3] == 3'b111)));
    assign o_opcode_mmx_any             = opcode_mmx_any;
    assign o_opcode_mmx_emms            = opcode_mmx_emms;
    assign o_opcode_sse_any             = opcode_sse_any;

    // Extension opcode geometry: all MMX/SSE/P6 encodings are 0F two-byte forms.
    assign opcode_ext_2byte = opcode_sgdt | opcode_mmx_any | opcode_sse_any |
                              opcode_x86_CMOVcc_conditional_move |
                              opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes |
                              opcode_x86_SYSENTER_fast_system_call |
                              opcode_x86_SYSEXIT_fast_system_return |
                              opcode_x86_FXSAVE_save_FPU_SSE_state |
                              opcode_x86_FXRSTOR_restore_FPU_SSE_state;
    assign opcode_ext_modrm = opcode_x87_esc | opcode_sgdt | (opcode_mmx_any & ~opcode_mmx_emms) |
                              opcode_sse_any |
                              opcode_x86_CMOVcc_conditional_move |
                              opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes |
                              opcode_x86_FXSAVE_save_FPU_SSE_state |
                              opcode_x86_FXRSTOR_restore_FPU_SSE_state;
    assign opcode_ext_imm8  = opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm |
                              opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm |
                              opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm |
                              opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm |
                              opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm |
                              opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm |
                              opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm |
                              opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm |
                              opcode_sse_CMPPS |
                              opcode_sse_CMPSS |
                              opcode_sse_SHUFPS |
                              opcode_sse_PSHUFW |
                              opcode_sse_PINSRW |
                              opcode_sse_PEXTRW;
    assign o_opcode_mmx_MOVQ_move_64_bit            = opcode_mmx_MOVQ_move_64_bit;
    assign o_opcode_mmx_MOVD_move_32_bit            = opcode_mmx_MOVD_move_32_bit;
    assign o_opcode_mmx_PADDB_add_packed_8_bit      = opcode_mmx_PADDB_add_packed_8_bit;
    assign o_opcode_mmx_PADDW_add_packed_16_bit     = opcode_mmx_PADDW_add_packed_16_bit;
    assign o_opcode_mmx_PADDD_add_packed_32_bit     = opcode_mmx_PADDD_add_packed_32_bit;
    assign o_opcode_mmx_PADDQ_add_packed_64_bit     = opcode_mmx_PADDQ_add_packed_64_bit;
    assign o_opcode_mmx_PSUBB_subtract_packed_8_bit = opcode_mmx_PSUBB_subtract_packed_8_bit;
    assign o_opcode_mmx_PSUBW_subtract_packed_16_bit = opcode_mmx_PSUBW_subtract_packed_16_bit;
    assign o_opcode_mmx_PSUBD_subtract_packed_32_bit = opcode_mmx_PSUBD_subtract_packed_32_bit;
    assign o_opcode_mmx_PSUBQ_subtract_packed_64_bit = opcode_mmx_PSUBQ_subtract_packed_64_bit;
    assign o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation = opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation;
    assign o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation = opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation;
    assign o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation = opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation;
    assign o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation = opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation;
    assign o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation = opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation;
    assign o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation = opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation;
    assign o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation = opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation;
    assign o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation = opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation;
    assign o_opcode_mmx_PMULLW_multiply_packed_16_bit_low = opcode_mmx_PMULLW_multiply_packed_16_bit_low;
    assign o_opcode_mmx_PMULHW_multiply_packed_16_bit_high = opcode_mmx_PMULHW_multiply_packed_16_bit_high;
    assign o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit = opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit;
    assign o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal = opcode_mmx_PCMPEQB_compare_packed_8_bit_equal;
    assign o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal = opcode_mmx_PCMPEQW_compare_packed_16_bit_equal;
    assign o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal = opcode_mmx_PCMPEQD_compare_packed_32_bit_equal;
    assign o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater = opcode_mmx_PCMPGTB_compare_packed_8_bit_greater;
    assign o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater = opcode_mmx_PCMPGTW_compare_packed_16_bit_greater;
    assign o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater = opcode_mmx_PCMPGTD_compare_packed_32_bit_greater;
    assign o_opcode_mmx_PAND_bitwise_and            = opcode_mmx_PAND_bitwise_and;
    assign o_opcode_mmx_PANDN_bitwise_and_not       = opcode_mmx_PANDN_bitwise_and_not;
    assign o_opcode_mmx_POR_bitwise_or              = opcode_mmx_POR_bitwise_or;
    assign o_opcode_mmx_PXOR_bitwise_xor            = opcode_mmx_PXOR_bitwise_xor;
    assign o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit = opcode_mmx_PSLLW_shift_left_logical_packed_16_bit;
    assign o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit = opcode_mmx_PSLLD_shift_left_logical_packed_32_bit;
    assign o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit = opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit;
    assign o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit = opcode_mmx_PSRLW_shift_right_logical_packed_16_bit;
    assign o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit = opcode_mmx_PSRLD_shift_right_logical_packed_32_bit;
    assign o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit = opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit;
    assign o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit = opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit;
    assign o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit = opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit;
    assign o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm = opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm;
    assign o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm = opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm;
    assign o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm = opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm;
    assign o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm = opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm;
    assign o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm = opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm;
    assign o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm = opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm;
    assign o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm = opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm;
    assign o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm = opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm;
    assign o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8 = opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8;
    assign o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16 = opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16;
    assign o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8 = opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8;
    assign o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16 = opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16;
    assign o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32 = opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32;
    assign o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64 = opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64;
    assign o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16 = opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16;
    assign o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32 = opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32;
    assign o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64 = opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64;
    assign o_opcode_mmx_EMMS_empty_MMX_state        = opcode_mmx_emms;
    assign o_opcode_sse_MOVAPS                      = opcode_sse_MOVAPS;
    assign o_opcode_sse_MOVUPS                      = opcode_sse_MOVUPS;
    assign o_opcode_sse_MOVSS                       = opcode_sse_MOVSS;
    assign o_opcode_sse_MOVLPS                      = opcode_sse_MOVLPS;
    assign o_opcode_sse_MOVHPS                      = opcode_sse_MOVHPS;
    assign o_opcode_sse_MOVHLPS                     = opcode_sse_MOVHLPS;
    assign o_opcode_sse_MOVLHPS                     = opcode_sse_MOVLHPS;
    assign o_opcode_sse_MOVNTPS                     = opcode_sse_MOVNTPS;
    assign o_opcode_sse_MOVMSKPS                    = opcode_sse_MOVMSKPS;
    assign o_opcode_sse_ADDPS                       = opcode_sse_ADDPS;
    assign o_opcode_sse_ADDSS                       = opcode_sse_ADDSS;
    assign o_opcode_sse_SUBPS                       = opcode_sse_SUBPS;
    assign o_opcode_sse_SUBSS                       = opcode_sse_SUBSS;
    assign o_opcode_sse_MULPS                       = opcode_sse_MULPS;
    assign o_opcode_sse_MULSS                       = opcode_sse_MULSS;
    assign o_opcode_sse_DIVPS                       = opcode_sse_DIVPS;
    assign o_opcode_sse_DIVSS                       = opcode_sse_DIVSS;
    assign o_opcode_sse_SQRTPS                      = opcode_sse_SQRTPS;
    assign o_opcode_sse_SQRTSS                      = opcode_sse_SQRTSS;
    assign o_opcode_sse_RCPPS                       = opcode_sse_RCPPS;
    assign o_opcode_sse_RCPSS                       = opcode_sse_RCPSS;
    assign o_opcode_sse_RSQRTPS                     = opcode_sse_RSQRTPS;
    assign o_opcode_sse_RSQRTSS                     = opcode_sse_RSQRTSS;
    assign o_opcode_sse_MAXPS                       = opcode_sse_MAXPS;
    assign o_opcode_sse_MAXSS                       = opcode_sse_MAXSS;
    assign o_opcode_sse_MINPS                       = opcode_sse_MINPS;
    assign o_opcode_sse_MINSS                       = opcode_sse_MINSS;
    assign o_opcode_sse_CMPPS                       = opcode_sse_CMPPS;
    assign o_opcode_sse_CMPSS                       = opcode_sse_CMPSS;
    assign o_opcode_sse_COMISS                      = opcode_sse_COMISS;
    assign o_opcode_sse_UCOMISS                     = opcode_sse_UCOMISS;
    assign o_opcode_sse_ANDPS                       = opcode_sse_ANDPS;
    assign o_opcode_sse_ANDNPS                      = opcode_sse_ANDNPS;
    assign o_opcode_sse_ORPS                        = opcode_sse_ORPS;
    assign o_opcode_sse_XORPS                       = opcode_sse_XORPS;
    assign o_opcode_sse_UNPCKLPS                    = opcode_sse_UNPCKLPS;
    assign o_opcode_sse_UNPCKHPS                    = opcode_sse_UNPCKHPS;
    assign o_opcode_sse_SHUFPS                      = opcode_sse_SHUFPS;
    assign o_opcode_sse_CVTPI2PS                    = opcode_sse_CVTPI2PS;
    assign o_opcode_sse_CVTSI2SS                    = opcode_sse_CVTSI2SS;
    assign o_opcode_sse_CVTTPS2PI                   = opcode_sse_CVTTPS2PI;
    assign o_opcode_sse_CVTTSS2SI                   = opcode_sse_CVTTSS2SI;
    assign o_opcode_sse_CVTPS2PI                    = opcode_sse_CVTPS2PI;
    assign o_opcode_sse_CVTSS2SI                    = opcode_sse_CVTSS2SI;
    assign o_opcode_sse_PAVGB                       = opcode_sse_PAVGB;
    assign o_opcode_sse_PAVGW                       = opcode_sse_PAVGW;
    assign o_opcode_sse_PEXTRW                      = opcode_sse_PEXTRW;
    assign o_opcode_sse_PINSRW                      = opcode_sse_PINSRW;
    assign o_opcode_sse_PMINUB                      = opcode_sse_PMINUB;
    assign o_opcode_sse_PMINSW                      = opcode_sse_PMINSW;
    assign o_opcode_sse_PMAXUB                      = opcode_sse_PMAXUB;
    assign o_opcode_sse_PMAXSW                      = opcode_sse_PMAXSW;
    assign o_opcode_sse_PMOVMSKB                    = opcode_sse_PMOVMSKB;
    assign o_opcode_sse_PMULHUW                     = opcode_sse_PMULHUW;
    assign o_opcode_sse_PSADBW                      = opcode_sse_PSADBW;
    assign o_opcode_sse_MASKMOVQ                    = opcode_sse_MASKMOVQ;
    assign o_opcode_sse_PSHUFW                      = opcode_sse_PSHUFW;
    assign o_opcode_sse_MOVNTQ                      = opcode_sse_MOVNTQ;
    assign o_opcode_sse_SFENCE                      = opcode_sse_SFENCE;
    assign o_opcode_sse_LDMXCSR                     = opcode_sse_LDMXCSR;
    assign o_opcode_sse_STMXCSR                     = opcode_sse_STMXCSR;
    assign o_opcode_sse_PREFETCHNTA                 = opcode_sse_PREFETCHNTA;
    assign o_opcode_sse_PREFETCHT0                  = opcode_sse_PREFETCHT0;
    assign o_opcode_sse_PREFETCHT1                  = opcode_sse_PREFETCHT1;
    assign o_opcode_sse_PREFETCHT2                  = opcode_sse_PREFETCHT2;
    assign o_opcode_x86_CMOVcc_conditional_move     = opcode_x86_CMOVcc_conditional_move;
    assign o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes = opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes;
    assign o_opcode_x86_SYSENTER_fast_system_call   = opcode_x86_SYSENTER_fast_system_call;
    assign o_opcode_x86_SYSEXIT_fast_system_return  = opcode_x86_SYSEXIT_fast_system_return;
    assign o_opcode_x86_FXSAVE_save_FPU_SSE_state   = opcode_x86_FXSAVE_save_FPU_SSE_state;
    assign o_opcode_x86_FXRSTOR_restore_FPU_SSE_state = opcode_x86_FXRSTOR_restore_FPU_SSE_state;
    assign o_tttn                       = operand_tttn;
    assign o_eee                        = operand_eee;

    // ============================================================
    // Operand outputs to UOP stage
    // ============================================================
    assign o_dec_displacement = operand_disp_value;
    assign o_dec_immediate    = operand_imm_value;
    // mod=11: r/m encodes a GPR; opcode forms (B8+r etc.) use field gpr.
    // For memory forms (mod != 11) the EA base takes priority over the reg field - the field_gpr_valid signal of ADD/AND/TEST etc.
    // would otherwise mistake ModRM.reg for the AGU base (register operands go through i_eee).
    // mod/rm/base are stale values on instructions without ModRM and must be gated by modrm_present.
    assign o_dec_base_reg_is_present  = operand_modrm_present ?
                                        (operand_base_reg_valid || operand_mod == 2'b11) :
                                        operand_field_gpr_valid;
    assign o_dec_base_reg_index       = operand_modrm_present ?
                                        (operand_mod == 2'b11 ? operand_rm : operand_base_reg_index) :
                                        operand_field_gpr_index;
    assign o_dec_index_reg_is_present = operand_modrm_present && operand_index_reg_valid;
    assign o_dec_index_reg_index      = operand_index_reg_index;
    // Segment override prefix (2E/36/...) wins over ModRM default DS/SS.
    assign o_dec_segment_reg_index     = prefix_group_2_segment_override
                                           ? prefix_segment_override_index
                                           : (operand_modrm_present ? operand_seg_reg_index_addr :
                                                                      `index_reg_seg__DS);
    assign o_dec_target_sreg_index = operand_target_sreg_index;
    assign o_dec_sib_scale_factor  = operand_scale;
    assign o_dec_modrm_mod         = operand_mod;
    assign o_gpr_bit_width         = operand_gpr_bit_width;
    assign o_dec_rep               = prefix_group_1_repeat_equal;
    assign o_dec_repne             = prefix_group_1_repeat_not_equal;
    assign o_dec_opsz_32           = i_default_size_32 ^ stage2_group_3_operand_size_r;
    assign o_dec_addrsz_32         = i_default_size_32 ^ stage2_group_4_address_size_r;

    // ============================================================
    // Prefix module instantiation (bytes[0:3])
    // ============================================================
    logic [ 3: 0][ 7: 0] prefix_instruction_bytes;
    always_comb begin
        for (int unsigned i = 0; i < 4; i++) begin
            prefix_instruction_bytes[i] = i_ifu_instruction[4'(i)];
        end
    end

    dec_x86_prefix u_prefix (
        .i_instruction                   (prefix_instruction_bytes),
        .o_group_1_lock_bus              (prefix_group_1_lock_bus),
        .o_group_1_repeat_not_equal      (prefix_group_1_repeat_not_equal),
        .o_group_1_repeat_equal          (prefix_group_1_repeat_equal),
        .o_group_1_bound                 (prefix_group_1_bound),
        .o_group_2_segment_override      (prefix_group_2_segment_override),
        .o_group_2_hint_branch_not_taken (prefix_group_2_hint_branch_not_taken),
        .o_group_2_hint_branch_taken     (prefix_group_2_hint_branch_taken),
        .o_group_3_operand_size          (prefix_group_3_operand_size),
        .o_group_4_address_size          (prefix_group_4_address_size),
        .o_group_1_is_present            (prefix_group_1_is_present),
        .o_group_2_is_present            (prefix_group_2_is_present),
        .o_group_3_is_present            (prefix_group_3_is_present),
        .o_group_4_is_present            (prefix_group_4_is_present),
        .o_segment_override_index        (prefix_segment_override_index),
        .o_consume_bytes_prefix_1        (prefix_consume_bytes_prefix_1),
        .o_consume_bytes_prefix_2        (prefix_consume_bytes_prefix_2),
        .o_consume_bytes_prefix_3        (prefix_consume_bytes_prefix_3),
        .o_consume_bytes_prefix_4        (prefix_consume_bytes_prefix_4),
        .o_error                         (prefix_error)
    );

    // ============================================================
    // Opcode module instantiation (bytes[prefix_count:prefix_count+3])
    // ============================================================
    // 4-byte window starting after prefixes (not a single zero-extended byte)
    always_comb begin
        for (int unsigned i = 0; i < 4; i++) begin
            // Live prefix count: stage1_prefix_bytes_r still holds the previous
            // instruction during the DECODE_PREFIX cycle that samples opcode size.
            opcode_instruction_bytes[i] = i_ifu_instruction[prefix_byte_count + 4'(i)];
        end
    end

    /* verilator lint_off PINMISSING */
    dec_x86_opcode u_opcode (
        .i_instruction                                     (opcode_instruction_bytes),
        .o_opcode_x86_AAA_ASCII_adjust_after_add           (opcode_aaa),
        .o_opcode_x86_AAD_ASCII_AX_before_div              (opcode_aad),
        .o_opcode_x86_AAM_ASCII_AX_after_mul               (opcode_aam),
        .o_opcode_x86_AAS_ASCII_adjust_after_sub           (opcode_aas),
        .o_opcode_x86_ADC_reg_to_reg_mem                   (opcode_adc_reg_to_reg_mem),
        .o_opcode_x86_ADC_reg_mem_to_reg                   (opcode_adc_reg_mem_to_reg),
        .o_opcode_x86_ADC_imm_to_reg_mem                   (opcode_adc_imm_to_reg_mem),
        .o_opcode_x86_ADC_imm_to_acc                       (opcode_adc_imm_to_acc),
        .o_opcode_x86_ADD_reg_to_reg_mem                   (opcode_add_reg_to_reg_mem),
        .o_opcode_x86_ADD_reg_mem_to_reg                   (opcode_add_reg_mem_to_reg),
        .o_opcode_x86_ADD_imm_to_reg_mem                   (opcode_add_imm_to_reg_mem),
        .o_opcode_x86_ADD_imm_to_acc                       (opcode_add_imm_to_acc),
        .o_opcode_x86_AND_reg_to_reg_mem                   (opcode_and_reg_to_reg_mem),
        .o_opcode_x86_AND_reg_mem_to_reg                   (opcode_and_reg_mem_to_reg),
        .o_opcode_x86_AND_imm_to_reg_mem                   (opcode_and_imm_to_reg_mem),
        .o_opcode_x86_AND_imm_to_acc                       (opcode_and_imm_to_acc),
        .o_opcode_x86_ARPL_adjust_RPL_field_of_selector    (opcode_arpl),
        .o_opcode_x86_BOUND_check_array_against_bounds     (opcode_bound),
        .o_opcode_x86_BSF_bit_scan_forward                 (opcode_bsf),
        .o_opcode_x86_BSR_bit_scan_reverse                 (opcode_bsr),
        .o_opcode_x86_BSWAP_byte_swap                      (opcode_bswap),
        .o_opcode_x86_BT_reg_mem_with_imm                  (opcode_bt_imm),
        .o_opcode_x86_BT_reg_mem_with_reg                  (opcode_bt_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm                 (opcode_btc_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg                 (opcode_btc_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm                 (opcode_btr_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg                 (opcode_btr_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm                 (opcode_bts_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg                 (opcode_bts_reg),
        .o_opcode_x86_CALL_in_same_segment_direct          (opcode_call_near_direct),
        .o_opcode_x86_CALL_in_same_segment_indirect        (opcode_call_near_indirect),
        .o_opcode_x86_CALL_in_other_segment_direct         (opcode_call_far_direct),
        .o_opcode_x86_CALL_in_other_segment_indirect       (opcode_call_far_indirect),
        .o_opcode_x86_CBW_convert_byte_to_word             (opcode_cbw),
        .o_opcode_x86_CDQ_convert_double_word_to_quad_word (opcode_cdq),
        .o_opcode_x86_CLC_carry                            (opcode_clc),
        .o_opcode_x86_CLD_dir                              (opcode_cld),
        .o_opcode_x86_CLI_int_en                           (opcode_cli),
        .o_opcode_x86_CLTS_clear_task_switched_flag        (opcode_clts),
        .o_opcode_x86_CMC_carry                            (opcode_cmc),
        .o_opcode_x86_CMP_mem_with_reg                     (opcode_cmp_mem_reg),
        .o_opcode_x86_CMP_reg_with_mem                     (opcode_cmp_reg_mem),
        .o_opcode_x86_CMP_imm_with_reg_mem                 (opcode_cmp_imm_reg_mem),
        .o_opcode_x86_CMP_imm_to_acc                       (opcode_cmp_imm_acc),
        .o_opcode_x86_CMPS_compare_string_operands         (opcode_cmps),
        .o_opcode_x86_CMPXCHG_compare_and_exchange         (opcode_cmpxchg),
        .o_opcode_x86_CPUID_CPU_identification             (opcode_cpuid),
        .o_opcode_x86_CWD_convert_word_to_double           (opcode_cwd),
        .o_opcode_x86_CWDE_convert_word_to_double          (opcode_cwde),
        .o_opcode_x86_DAA_decimal_adjust_AL_after_add      (opcode_daa),
        .o_opcode_x86_DAS_decimal_adjust_AL_after_sub      (opcode_das),
        .o_opcode_x86_DEC_reg_mem                          (opcode_dec_reg_mem),
        .o_opcode_x86_DEC_reg                              (opcode_dec_reg),
        .o_opcode_x86_DIV_acc_by_reg_mem                   (opcode_div),
        .o_opcode_x86_HLT_halt                             (opcode_hlt),
        .o_opcode_x86_IDIV_acc_by_reg_mem                  (opcode_idiv),
        .o_opcode_x86_IMUL_acc_with_reg_mem                (opcode_imul_acc),
        .o_opcode_x86_IMUL_reg_with_reg_mem                (opcode_imul_reg),
        .o_opcode_x86_IMUL_reg_mem_with_imm_to_reg         (opcode_imul_imm),
        .o_opcode_x86_IN_port_fixed                        (opcode_in_fixed),
        .o_opcode_x86_IN_port_variable                     (opcode_in_var),
        .o_opcode_x86_INC_reg_mem                          (opcode_inc_reg_mem),
        .o_opcode_x86_INC_reg                              (opcode_inc_reg),
        .o_opcode_x86_INS_input_from_DX_port               (opcode_ins),
.o_opcode_str_w                                 (opcode_str_w),
        .o_opcode_x86_INT_interrupt_type_n                                       (opcode_int_n),
        .o_opcode_x86_INT_interrupt_type_3                                       (opcode_int_3),
        .o_opcode_x86_INT_interrupt_type_4                                       (opcode_int_4),
        .o_opcode_x86_INVD_invalidate_cache                                      (opcode_invd),
        .o_opcode_x86_INVLPG_invalidate_TLB_entry                                (opcode_invlpg),
        .o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size (opcode_invpcid),
        .o_opcode_x86_IRET_interrupt_return                                      (opcode_iret),
        .o_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp                         (opcode_jcc_short),
        .o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp                          (opcode_jcc_near),
        .o_opcode_x86_JCXZ_jump_on_CX_zero                                       (opcode_jcxz),
        .o_opcode_x86_JMP_to_same_segment_short                                  (opcode_jmp_short),
        .o_opcode_x86_JMP_to_same_segment_direct                                 (opcode_jmp_near_direct),
        .o_opcode_x86_JMP_to_same_segment_indirect                               (opcode_jmp_near_indirect),
        .o_opcode_x86_JMP_to_other_segment_direct                                (opcode_jmp_far_direct),
        .o_opcode_x86_JMP_to_other_segment_indirect                              (opcode_jmp_far_indirect),
        .o_opcode_x86_LAHF_load_flags_to_ah                                      (opcode_lahf),
        .o_opcode_x86_LAR_load_access_rights_byte                                (opcode_lar),
        .o_opcode_x86_LDS_load_pointer_to_DS                                     (opcode_lds),
        .o_opcode_x86_LEA_load_effective_address_to_reg                          (opcode_lea),
        .o_opcode_x86_ENTER_enter_procedure                                      (opcode_enter),
        .o_opcode_x86_LEAVE_high_level_procedure_exit                            (opcode_leave),
        .o_opcode_x86_LES_load_pointer_to_ES                                     (opcode_les),
        .o_opcode_x86_LFS_load_pointer_to_FS                                     (opcode_lfs),
        .o_opcode_x86_LGDT_load_global_descriptor_table_reg                      (opcode_lgdt),
        .o_opcode_x86_LGS_load_pointer_to_GS                                     (opcode_lgs),
        .o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg                   (opcode_lidt),
        .o_opcode_x86_LLDT_load_local_descriptor_table_reg                       (opcode_lldt),
        .o_opcode_x86_LMSW_load_status_word                                      (opcode_lmsw),
        .o_opcode_x86_LODS_load_string_operand                                   (opcode_lods),
        .o_opcode_x86_LOOP_count                                                 (opcode_loop),
        .o_opcode_x86_LOOPZ_count_while_zero                                     (opcode_loopz),
        .o_opcode_x86_LOOPNZ_count_while_not_zero                                (opcode_loopnz),
        .o_opcode_x86_LSL_load_segment_limit                                     (opcode_lsl),
        .o_opcode_x86_LSS_load_pointer_to_SS                                     (opcode_lss),
        .o_opcode_x86_LTR_load_task_register                                     (opcode_ltr),
        .o_opcode_x86_MOV_reg_to_reg_mem                                         (opcode_mov_reg_to_reg_mem),
        .o_opcode_x86_MOV_reg_mem_to_reg                                         (opcode_mov_reg_mem_to_reg),
        .o_opcode_x86_MOV_imm_to_reg_mem                                         (opcode_mov_imm_to_reg_mem),
        .o_opcode_x86_MOV_imm_to_reg                                             (opcode_mov_imm_to_reg),
        .o_opcode_x86_MOV_mem_to_acc                                             (opcode_mov_mem_to_acc),
        .o_opcode_x86_MOV_acc_to_mem                                             (opcode_mov_acc_to_mem),
        .o_opcode_x86_MOV_CR_from_reg                                            (opcode_mov_cr_from_reg),
        .o_opcode_x86_MOV_reg_from_CR                                            (opcode_mov_reg_from_cr),
        .o_opcode_x86_MOV_DR_from_reg                                            (opcode_mov_dr_from_reg),
        .o_opcode_x86_MOV_reg_from_DR                                            (opcode_mov_reg_from_dr),
        .o_opcode_x86_MOV_TR_from_reg                                            (opcode_mov_tr_from_reg),
        .o_opcode_x86_MOV_reg_from_TR                                            (opcode_mov_reg_from_tr),
        .o_opcode_x86_MOV_reg_mem_to_sreg                                        (opcode_mov_reg_mem_to_sreg),
        .o_opcode_x86_MOV_sreg_to_reg_mem                                        (opcode_mov_sreg_to_reg_mem),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg        (opcode_movbe_mem_reg),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem        (opcode_movbe_reg_mem),
        .o_opcode_x86_MOVS_move_data_from_string_to_string                       (opcode_movs),
        .o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg                 (opcode_movsx),
        .o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg                 (opcode_movzx),
        .o_opcode_x86_MUL_acc_with_reg_mem                                       (opcode_mul),
        .o_opcode_x86_NEG_two_s_complement_negation                              (opcode_neg),
        .o_opcode_x86_NOP_no_operation                                           (opcode_nop),
        .o_opcode_x86_NOP_no_operation_multi_byte                                (opcode_nop_multibyte),
        .o_opcode_x86_NOT_one_s_complement_negation                              (opcode_not),
        .o_opcode_x86_OR_reg_to_reg_mem                                          (opcode_or_reg_to_reg_mem),
        .o_opcode_x86_OR_reg_mem_to_reg                                          (opcode_or_reg_mem_to_reg),
        .o_opcode_x86_OR_imm_to_reg_mem                                          (opcode_or_imm_to_reg_mem),
        .o_opcode_x86_OR_imm_to_acc                                              (opcode_or_imm_to_acc),
        .o_opcode_x86_OUT_port_fixed                                             (opcode_out_fixed),
        .o_opcode_x86_OUT_port_variable                                          (opcode_out_var),
        .o_opcode_x86_OUTS_output_string                                         (opcode_outs),
        .o_opcode_x86_POP_reg_mem                                                (opcode_pop_reg_mem),
        .o_opcode_x86_POP_reg                                                    (opcode_pop_reg),
        .o_opcode_x86_POP_sreg_2                                                 (opcode_pop_sreg_2),
        .o_opcode_x86_POP_sreg_3                                                 (opcode_pop_sreg_3),
        .o_opcode_x86_POPA_popa_gpr                                              (opcode_popa),
        .o_opcode_x86_POPF_popf_flags                                            (opcode_popf),
        .o_opcode_x86_PUSH_reg_mem                                               (opcode_push_reg_mem),
        .o_opcode_x86_PUSH_reg                                                   (opcode_push_reg),
        .o_opcode_x86_PUSH_sreg_2                                                (opcode_push_sreg_2),
        .o_opcode_x86_PUSH_sreg_3                                                (opcode_push_sreg_3),
        .o_opcode_x86_PUSH_imm                                                   (opcode_push_imm),
        .o_opcode_x86_PUSH_pusha_gpr                                             (opcode_pusha),
        .o_opcode_x86_PUSHF_pushf_flags                                          (opcode_pushf),
        .o_opcode_x86_RCL_reg_mem_by_1                                           (opcode_rcl_1),
        .o_opcode_x86_RCL_reg_mem_by_CL                                          (opcode_rcl_cl),
        .o_opcode_x86_RCL_reg_mem_by_imm                                         (opcode_rcl_imm),
        .o_opcode_x86_RCR_reg_mem_by_1                                           (opcode_rcr_1),
        .o_opcode_x86_RCR_reg_mem_by_CL                                          (opcode_rcr_cl),
        .o_opcode_x86_RCR_reg_mem_by_imm                                         (opcode_rcr_imm),
        .o_opcode_x86_RDMSR_read_from_model_specific_reg                         (opcode_rdmsr),
        .o_opcode_x86_RDPMC_read_performance_monitoring_counters                 (opcode_rdpmc),
        .o_opcode_x86_RDTSC_read_time_stamp_counter                              (opcode_rdtsc),
        .o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id             (opcode_rdtscp),
        .o_opcode_x86_RET_ret_near                                               (opcode_ret_near),
        .o_opcode_x86_RET_ret_near_imm                                           (opcode_ret_near_imm),
        .o_opcode_x86_RET_ret_far                                                (opcode_ret_far),
        .o_opcode_x86_RET_ret_far_imm                                            (opcode_ret_far_imm),
        .o_opcode_x86_ROL_reg_mem_by_1                                           (opcode_rol_1),
        .o_opcode_x86_ROL_reg_mem_by_CL                                          (opcode_rol_cl),
        .o_opcode_x86_ROL_reg_mem_by_imm                                         (opcode_rol_imm),
        .o_opcode_x86_ROR_reg_mem_by_1                                           (opcode_ror_1),
        .o_opcode_x86_ROR_reg_mem_by_CL                                          (opcode_ror_cl),
        .o_opcode_x86_ROR_reg_mem_by_imm                                         (opcode_ror_imm),
        .o_opcode_x86_RSM_resume_from_system_management_mode                     (opcode_rsm),
        .o_opcode_x86_SAHF_store_ah_to_flags                                     (opcode_sahf),
        .o_opcode_x86_SAR_reg_mem_by_1                                           (opcode_sar_1),
        .o_opcode_x86_SAR_reg_mem_by_CL                                          (opcode_sar_cl),
        .o_opcode_x86_SAR_reg_mem_by_imm                                         (opcode_sar_imm),
        .o_opcode_x86_SBB_reg_to_reg_mem                                         (opcode_sbb_reg_to_reg_mem),
        .o_opcode_x86_SBB_reg_mem_to_reg                                         (opcode_sbb_reg_mem_to_reg),
        .o_opcode_x86_SBB_imm_to_reg_mem                                         (opcode_sbb_imm_to_reg_mem),
        .o_opcode_x86_SBB_imm_to_acc                                             (opcode_sbb_imm_to_acc),
        .o_opcode_x86_SCAS_scan_string                                           (opcode_scas),
        .o_opcode_x86_SETcc_byte_set_on_condition                                (opcode_setcc),
        .o_opcode_x86_SGDT_store_global_descriptor_table_register                (opcode_sgdt),
        .o_opcode_x86_SHL_reg_mem_by_1                                           (opcode_shl_1),
        .o_opcode_x86_SHL_reg_mem_by_CL                                          (opcode_shl_cl),
        .o_opcode_x86_SHL_reg_mem_by_imm                                         (opcode_shl_imm),
        .o_opcode_x86_SHLD_reg_mem_by_imm                                        (opcode_shld_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL                                         (opcode_shld_cl),
        .o_opcode_x86_SHR_reg_mem_by_1                                           (opcode_shr_1),
        .o_opcode_x86_SHR_reg_mem_by_CL                                          (opcode_shr_cl),
        .o_opcode_x86_SHR_reg_mem_by_imm                                         (opcode_shr_imm),
        .o_opcode_x86_SHRD_reg_mem_by_imm                                        (opcode_shrd_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL                                         (opcode_shrd_cl),
        .o_opcode_x86_SIDT_store_interrupt_descriptor_table_register             (opcode_sidt),
        .o_opcode_x86_SLDT_store_local_descriptor_table_register                 (opcode_sldt),
        .o_opcode_x86_SMSW_store_machine_status_word                             (opcode_smsw),
        .o_opcode_x86_STC_carry                                                  (opcode_stc),
        .o_opcode_x86_STD_dir                                                    (opcode_std),
        .o_opcode_x86_STI_int_en                                                 (opcode_sti),
        .o_opcode_x86_STOS_store_string_data                                     (opcode_stos),
        .o_opcode_x86_STR_store_task_register                                    (opcode_str),
        .o_opcode_x86_SUB_reg_to_reg_mem                                         (opcode_sub_reg_to_reg_mem),
        .o_opcode_x86_SUB_reg_mem_to_reg                                         (opcode_sub_reg_mem_to_reg),
        .o_opcode_x86_SUB_imm_to_reg_mem                                         (opcode_sub_imm_to_reg_mem),
        .o_opcode_x86_SUB_imm_to_acc                                             (opcode_sub_imm_to_acc),
        .o_opcode_x86_TEST_reg_mem_and_reg                                       (opcode_test_reg_mem),
        .o_opcode_x86_TEST_imm_and_reg_mem                                       (opcode_test_imm_reg_mem),
        .o_opcode_x86_TEST_imm_to_acc                                            (opcode_test_imm_acc),
        .o_opcode_x86_UD0_undefined_instruction                                  (opcode_ud0),
        .o_opcode_x86_UD1_undefined_instruction                                  (opcode_ud1),
        .o_opcode_x86_UD2_undefined_instruction                                  (opcode_ud2),
        .o_opcode_x86_VERR_verify_a_segment_for_reading                          (opcode_verr),
        .o_opcode_x86_VERW_verify_a_segment_for_writing                          (opcode_verw),
        .o_opcode_x86_WAIT_wait                                                  (opcode_wait),
        .o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache                 (opcode_wbinvd),
        .o_opcode_x86_WRMSR_write_to_model_specific_register                     (opcode_wrmsr),
        .o_opcode_x86_XADD_exchange_and_add                                      (opcode_xadd),
        .o_opcode_x86_XCHG_reg_mem_with_reg                                      (opcode_xchg_reg_mem),
        .o_opcode_x86_XCHG_reg_with_acc_short                                    (opcode_xchg_acc),
        .o_opcode_x86_XLAT_table_look_up_translation                             (opcode_xlat),
        .o_opcode_x86_XOR_reg_to_reg_mem                                         (opcode_xor_reg_to_reg_mem),
        .o_opcode_x86_XOR_reg_mem_to_reg                                         (opcode_xor_reg_mem_to_reg),
        .o_opcode_x86_XOR_imm_to_reg_mem                                         (opcode_xor_imm_to_reg_mem),
        .o_opcode_x86_XOR_imm_to_acc                                             (opcode_xor_imm_to_acc),
        .o_opcode_x86_CMOVcc_conditional_move                                    (opcode_x86_CMOVcc_conditional_move),
        .o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes                     (opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes),
        .o_opcode_x86_SYSENTER_fast_system_call                                  (opcode_x86_SYSENTER_fast_system_call),
        .o_opcode_x86_SYSEXIT_fast_system_return                                 (opcode_x86_SYSEXIT_fast_system_return),
        .o_opcode_x86_FXSAVE_save_FPU_SSE_state                                  (opcode_x86_FXSAVE_save_FPU_SSE_state),
        .o_opcode_x86_FXRSTOR_restore_FPU_SSE_state                              (opcode_x86_FXRSTOR_restore_FPU_SSE_state)
    );
    /* verilator lint_on PINMISSING */

    // x87 ESC opcodes: fine-grained decode via dec_x87_opcode/operand/encode
    dec_x87_opcode u_x87_opcode (
        .i_instruction                    (opcode_instruction_bytes),
        .o_opcode_x87_FLD_load_real       (x87_op_FLD_load_real),
        .o_opcode_x87_FST_store_real      (x87_op_FST_store_real),
        .o_opcode_x87_FSTP_store_pop_real (x87_op_FSTP_store_pop_real),
        .o_opcode_x87_FILD_load_int       (x87_op_FILD_load_int),
        .o_opcode_x87_FIST_store_int      (x87_op_FIST_store_int),
        .o_opcode_x87_FISTP_store_pop_int (x87_op_FISTP_store_pop_int),
        .o_opcode_x87_FADD                (x87_op_FADD),
        .o_opcode_x87_FMUL                (x87_op_FMUL),
        .o_opcode_x87_FCOM                (x87_op_FCOM),
        .o_opcode_x87_FCOMP               (x87_op_FCOMP),
        .o_opcode_x87_FSUB                (x87_op_FSUB),
        .o_opcode_x87_FSUBR               (x87_op_FSUBR),
        .o_opcode_x87_FDIV                (x87_op_FDIV),
        .o_opcode_x87_FDIVR               (x87_op_FDIVR),
        .o_opcode_x87_FLD_STi             (x87_op_FLD_STi),
        .o_opcode_x87_FXCH                (x87_op_FXCH),
        .o_opcode_x87_FFREE               (),
        .o_opcode_x87_FST_STi             (x87_op_FST_STi),
        .o_opcode_x87_FINCSTP             (),
        .o_opcode_x87_FDECSTP             (),
        .o_opcode_x87_FINIT               (x87_op_FINIT),
        .o_opcode_x87_FCLEX               (x87_op_FCLEX),
        .o_opcode_x87_FNSTSW              ()
    );

    dec_x87_operand u_x87_operand (
        .o_op_x87_is_memory               (x87_op_is_memory),
        .o_op_x87_is_reg_stack            (),
        .o_op_x87_sti                     (x87_sti),
        .o_op_x87_use_st0                 (),
        .o_op_x87_use_sti                 (),
        .o_op_x87_mem_real32              (),
        .o_op_x87_mem_real64              (),
        .o_op_x87_mem_int16               (),
        .o_op_x87_mem_int32               (),
        .o_op_x87_mem_int64               (),
        .o_op_x87_mem_bcd                 (),
        .i_opcode_x87_FLD_load_real       (x87_op_FLD_load_real),
        .i_opcode_x87_FST_store_real      (x87_op_FST_store_real),
        .i_opcode_x87_FSTP_store_pop_real (x87_op_FSTP_store_pop_real),
        .i_opcode_x87_FILD_load_int       (x87_op_FILD_load_int),
        .i_opcode_x87_FIST_store_int      (x87_op_FIST_store_int),
        .i_opcode_x87_FISTP_store_pop_int (x87_op_FISTP_store_pop_int),
        .i_opcode_x87_FADD                (x87_op_FADD),
        .i_opcode_x87_FMUL                (x87_op_FMUL),
        .i_opcode_x87_FSUB                (x87_op_FSUB),
        .i_opcode_x87_FDIV                (x87_op_FDIV),
        .i_opcode_x87_FLD_STi             (x87_op_FLD_STi),
        .i_opcode_x87_FXCH                (x87_op_FXCH),
        .i_instruction                    (opcode_instruction_bytes)
    );

    dec_x87_encode u_x87_encode (
        .o_x87_any                        (x87_any),
        .o_x87_exe_subop                  (x87_exe_subop),
        .o_x87_mem_access                 (x87_mem_access),
        .o_x87_is_store                   (x87_is_store),
        .i_opcode_x87_FLD_load_real       (x87_op_FLD_load_real),
        .i_opcode_x87_FST_store_real      (x87_op_FST_store_real),
        .i_opcode_x87_FSTP_store_pop_real (x87_op_FSTP_store_pop_real),
        .i_opcode_x87_FILD_load_int       (x87_op_FILD_load_int),
        .i_opcode_x87_FIST_store_int      (x87_op_FIST_store_int),
        .i_opcode_x87_FISTP_store_pop_int (x87_op_FISTP_store_pop_int),
        .i_opcode_x87_FADD                (x87_op_FADD),
        .i_opcode_x87_FMUL                (x87_op_FMUL),
        .i_opcode_x87_FCOM                (x87_op_FCOM),
        .i_opcode_x87_FCOMP               (x87_op_FCOMP),
        .i_opcode_x87_FSUB                (x87_op_FSUB),
        .i_opcode_x87_FSUBR               (x87_op_FSUBR),
        .i_opcode_x87_FDIV                (x87_op_FDIV),
        .i_opcode_x87_FDIVR               (x87_op_FDIVR),
        .i_opcode_x87_FLD_STi             (x87_op_FLD_STi),
        .i_opcode_x87_FXCH                (x87_op_FXCH),
        .i_opcode_x87_FST_STi             (x87_op_FST_STi),
        .i_opcode_x87_FINIT               (x87_op_FINIT),
        .i_opcode_x87_FCLEX               (x87_op_FCLEX),
        .i_op_x87_is_memory               (x87_op_is_memory)
    );

    assign opcode_x87_esc = x87_any |
        ((opcode_instruction_bytes[0][ 7: 4] == 4'hD) &&
         (opcode_instruction_bytes[0][ 3: 0] >= 4'h8));

    dec_mmx_opcode u_mmx_opcode (
        .o_opcode_mmx_MOVQ_move_64_bit                                   (opcode_mmx_MOVQ_move_64_bit),
        .o_opcode_mmx_MOVD_move_32_bit                                   (opcode_mmx_MOVD_move_32_bit),
        .o_opcode_mmx_PADDB_add_packed_8_bit                             (opcode_mmx_PADDB_add_packed_8_bit),
        .o_opcode_mmx_PADDW_add_packed_16_bit                            (opcode_mmx_PADDW_add_packed_16_bit),
        .o_opcode_mmx_PADDD_add_packed_32_bit                            (opcode_mmx_PADDD_add_packed_32_bit),
        .o_opcode_mmx_PADDQ_add_packed_64_bit                            (opcode_mmx_PADDQ_add_packed_64_bit),
        .o_opcode_mmx_PSUBB_subtract_packed_8_bit                        (opcode_mmx_PSUBB_subtract_packed_8_bit),
        .o_opcode_mmx_PSUBW_subtract_packed_16_bit                       (opcode_mmx_PSUBW_subtract_packed_16_bit),
        .o_opcode_mmx_PSUBD_subtract_packed_32_bit                       (opcode_mmx_PSUBD_subtract_packed_32_bit),
        .o_opcode_mmx_PSUBQ_subtract_packed_64_bit                       (opcode_mmx_PSUBQ_subtract_packed_64_bit),
        .o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation          (opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation),
        .o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation         (opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation),
        .o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation       (opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation),
        .o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation      (opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation),
        .o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation     (opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation),
        .o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation    (opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation),
        .o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation  (opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation),
        .o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation (opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation),
        .o_opcode_mmx_PMULLW_multiply_packed_16_bit_low                  (opcode_mmx_PMULLW_multiply_packed_16_bit_low),
        .o_opcode_mmx_PMULHW_multiply_packed_16_bit_high                 (opcode_mmx_PMULHW_multiply_packed_16_bit_high),
        .o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit             (opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit),
        .o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal                 (opcode_mmx_PCMPEQB_compare_packed_8_bit_equal),
        .o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal                (opcode_mmx_PCMPEQW_compare_packed_16_bit_equal),
        .o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal                (opcode_mmx_PCMPEQD_compare_packed_32_bit_equal),
        .o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater               (opcode_mmx_PCMPGTB_compare_packed_8_bit_greater),
        .o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater              (opcode_mmx_PCMPGTW_compare_packed_16_bit_greater),
        .o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater              (opcode_mmx_PCMPGTD_compare_packed_32_bit_greater),
        .o_opcode_mmx_PAND_bitwise_and                                   (opcode_mmx_PAND_bitwise_and),
        .o_opcode_mmx_PANDN_bitwise_and_not                              (opcode_mmx_PANDN_bitwise_and_not),
        .o_opcode_mmx_POR_bitwise_or                                     (opcode_mmx_POR_bitwise_or),
        .o_opcode_mmx_PXOR_bitwise_xor                                   (opcode_mmx_PXOR_bitwise_xor),
        .o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit             (opcode_mmx_PSLLW_shift_left_logical_packed_16_bit),
        .o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit             (opcode_mmx_PSLLD_shift_left_logical_packed_32_bit),
        .o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit             (opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit),
        .o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit            (opcode_mmx_PSRLW_shift_right_logical_packed_16_bit),
        .o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit            (opcode_mmx_PSRLD_shift_right_logical_packed_32_bit),
        .o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit            (opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit),
        .o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit         (opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit),
        .o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit         (opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit),
        .o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm         (opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm),
        .o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm         (opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm),
        .o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm         (opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm),
        .o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm        (opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm),
        .o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm        (opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm),
        .o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm        (opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm),
        .o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm     (opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm),
        .o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm     (opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm),
        .o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8              (opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8),
        .o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16             (opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16),
        .o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8            (opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8),
        .o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16               (opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16),
        .o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32              (opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32),
        .o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64              (opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64),
        .o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16                (opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16),
        .o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32               (opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32),
        .o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64               (opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64),
        .o_opcode_mmx_EMMS_empty_MMX_state                               (opcode_mmx_emms),
        .o_opcode_mmx_any                                                (opcode_mmx_any),
        .i_instruction                                                   (opcode_instruction_bytes)
    );

    dec_sse_opcode u_sse_opcode (
        .o_opcode_sse_any         (opcode_sse_any),
        .o_opcode_sse_MOVAPS      (opcode_sse_MOVAPS),
        .o_opcode_sse_MOVUPS      (opcode_sse_MOVUPS),
        .o_opcode_sse_MOVSS       (opcode_sse_MOVSS),
        .o_opcode_sse_MOVLPS      (opcode_sse_MOVLPS),
        .o_opcode_sse_MOVHPS      (opcode_sse_MOVHPS),
        .o_opcode_sse_MOVHLPS     (opcode_sse_MOVHLPS),
        .o_opcode_sse_MOVLHPS     (opcode_sse_MOVLHPS),
        .o_opcode_sse_MOVNTPS     (opcode_sse_MOVNTPS),
        .o_opcode_sse_MOVMSKPS    (opcode_sse_MOVMSKPS),
        .o_opcode_sse_ADDPS       (opcode_sse_ADDPS),
        .o_opcode_sse_ADDSS       (opcode_sse_ADDSS),
        .o_opcode_sse_SUBPS       (opcode_sse_SUBPS),
        .o_opcode_sse_SUBSS       (opcode_sse_SUBSS),
        .o_opcode_sse_MULPS       (opcode_sse_MULPS),
        .o_opcode_sse_MULSS       (opcode_sse_MULSS),
        .o_opcode_sse_DIVPS       (opcode_sse_DIVPS),
        .o_opcode_sse_DIVSS       (opcode_sse_DIVSS),
        .o_opcode_sse_SQRTPS      (opcode_sse_SQRTPS),
        .o_opcode_sse_SQRTSS      (opcode_sse_SQRTSS),
        .o_opcode_sse_RCPPS       (opcode_sse_RCPPS),
        .o_opcode_sse_RCPSS       (opcode_sse_RCPSS),
        .o_opcode_sse_RSQRTPS     (opcode_sse_RSQRTPS),
        .o_opcode_sse_RSQRTSS     (opcode_sse_RSQRTSS),
        .o_opcode_sse_MAXPS       (opcode_sse_MAXPS),
        .o_opcode_sse_MAXSS       (opcode_sse_MAXSS),
        .o_opcode_sse_MINPS       (opcode_sse_MINPS),
        .o_opcode_sse_MINSS       (opcode_sse_MINSS),
        .o_opcode_sse_CMPPS       (opcode_sse_CMPPS),
        .o_opcode_sse_CMPSS       (opcode_sse_CMPSS),
        .o_opcode_sse_COMISS      (opcode_sse_COMISS),
        .o_opcode_sse_UCOMISS     (opcode_sse_UCOMISS),
        .o_opcode_sse_ANDPS       (opcode_sse_ANDPS),
        .o_opcode_sse_ANDNPS      (opcode_sse_ANDNPS),
        .o_opcode_sse_ORPS        (opcode_sse_ORPS),
        .o_opcode_sse_XORPS       (opcode_sse_XORPS),
        .o_opcode_sse_UNPCKLPS    (opcode_sse_UNPCKLPS),
        .o_opcode_sse_UNPCKHPS    (opcode_sse_UNPCKHPS),
        .o_opcode_sse_SHUFPS      (opcode_sse_SHUFPS),
        .o_opcode_sse_CVTPI2PS    (opcode_sse_CVTPI2PS),
        .o_opcode_sse_CVTSI2SS    (opcode_sse_CVTSI2SS),
        .o_opcode_sse_CVTTPS2PI   (opcode_sse_CVTTPS2PI),
        .o_opcode_sse_CVTTSS2SI   (opcode_sse_CVTTSS2SI),
        .o_opcode_sse_CVTPS2PI    (opcode_sse_CVTPS2PI),
        .o_opcode_sse_CVTSS2SI    (opcode_sse_CVTSS2SI),
        .o_opcode_sse_PAVGB       (opcode_sse_PAVGB),
        .o_opcode_sse_PAVGW       (opcode_sse_PAVGW),
        .o_opcode_sse_PEXTRW      (opcode_sse_PEXTRW),
        .o_opcode_sse_PINSRW      (opcode_sse_PINSRW),
        .o_opcode_sse_PMINUB      (opcode_sse_PMINUB),
        .o_opcode_sse_PMINSW      (opcode_sse_PMINSW),
        .o_opcode_sse_PMAXUB      (opcode_sse_PMAXUB),
        .o_opcode_sse_PMAXSW      (opcode_sse_PMAXSW),
        .o_opcode_sse_PMOVMSKB    (opcode_sse_PMOVMSKB),
        .o_opcode_sse_PMULHUW     (opcode_sse_PMULHUW),
        .o_opcode_sse_PSADBW      (opcode_sse_PSADBW),
        .o_opcode_sse_MASKMOVQ    (opcode_sse_MASKMOVQ),
        .o_opcode_sse_PSHUFW      (opcode_sse_PSHUFW),
        .o_opcode_sse_MOVNTQ      (opcode_sse_MOVNTQ),
        .o_opcode_sse_SFENCE      (opcode_sse_SFENCE),
        .o_opcode_sse_LDMXCSR     (opcode_sse_LDMXCSR),
        .o_opcode_sse_STMXCSR     (opcode_sse_STMXCSR),
        .o_opcode_sse_PREFETCHNTA (opcode_sse_PREFETCHNTA),
        .o_opcode_sse_PREFETCHT0  (opcode_sse_PREFETCHT0),
        .o_opcode_sse_PREFETCHT1  (opcode_sse_PREFETCHT1),
        .o_opcode_sse_PREFETCHT2  (opcode_sse_PREFETCHT2),
        .i_prefix_f2          (prefix_group_1_repeat_not_equal),
        .i_prefix_f3          (prefix_group_1_repeat_equal),
        .i_prefix_66          (prefix_group_3_operand_size),
        .i_instruction        (opcode_instruction_bytes)
    );

    // ============================================================
    // Operand module instantiation (bytes[prefix_count ..] includes opcode)
    // Field expects opcode at [0]; disp/imm are sliced after opcode+modrm+sib.
    // ============================================================
    logic [15: 0][ 7: 0] operand_instruction_bytes;
    logic [ 3: 0]        operand_byte_offset;
    assign operand_byte_offset = stage2_prefix_bytes_r;

    always_comb begin
        for (int unsigned i = 0; i < 16; i++) begin
            operand_instruction_bytes[i] = (int'(operand_byte_offset) + i < 16) ?
                i_ifu_instruction[4'(int'(operand_byte_offset) + i)] : 8'h00;
        end
    end

    /* verilator lint_off PINMISSING */
    /* verilator lint_off PINCONNECTEMPTY */
    dec_x86_operand u_operand (
        .i_instruction_bytes         (operand_instruction_bytes),
        // CS.D (and real-mode default 16): drives ModR/M 16/32 and operand size.
        .i_default_op_size                                                       ({2'b0, i_default_size_32}),
        .i_opsz_override                                                         (stage2_group_3_operand_size_r),
        .i_adsz_override                                                         (stage2_group_4_address_size_r),
        .i_opcode_x86_CMOVcc_conditional_move                                    (opcode_x86_CMOVcc_conditional_move),
        .i_opcode_ext_2byte                                                      (opcode_ext_2byte),
        .i_opcode_ext_modrm                                                      (opcode_ext_modrm),
        .i_opcode_ext_imm8                                                       (opcode_ext_imm8),
        .o_tttn                                                                  (operand_tttn),
        .o_gpr_reg_index_valid                                                   (operand_field_gpr_valid),
        .o_gpr_reg_index                                                         (operand_field_gpr_index),
        .o_seg_reg_index_valid                                                   (),
        .o_seg_reg_index                                                         (operand_target_sreg_index),
        .o_w_valid                                                               (),
        .o_w                                                                     (),
        .o_s_valid                                                               (),
        .o_s                                                                     (),
        .o_eee                                                                   (operand_eee),
        .o_modrm_present                                                         (operand_modrm_present),
        .o_mod                                                                   (operand_mod),
        .o_rm                                                                    (operand_rm),
        .o_imm_size_full                                                         (),
        .o_imm_size_16b                                                          (),
        .o_imm_size_8b                                                           (),
        .o_imm_present                                                           (),
        .o_disp_size_full                                                        (),
        .o_disp_size_8b                                                          (),
        .o_disp_present                                                          (),
        .o_opcode_byte_1                                                         (operand_opcode_byte_1),
        .o_opcode_byte_2                                                         (operand_opcode_byte_2),
        .o_opcode_byte_3                                                         (operand_opcode_byte_3),
        .o_seg_reg_index_addr                                                    (operand_seg_reg_index_addr),
        .o_base_reg_valid                                                        (operand_base_reg_valid),
        .o_base_reg_index                                                        (operand_base_reg_index),
        .o_index_reg_valid                                                       (operand_index_reg_valid),
        .o_index_reg_index                                                       (operand_index_reg_index),
        .o_gpr_reg_valid                                                         (),
        .o_gpr_reg_index_addr                                                    (),
        .o_gpr_reg_bit_width                                                     (operand_gpr_bit_width),
        .o_disp_present_addr                                                     (),
        .o_disp_size_8b_addr                                                     (),
        .o_disp_size_16b                                                         (),
        .o_disp_size_32b                                                         (),
        .o_sib_present                                                           (),
        .o_scale                                                                 (operand_scale),
        .o_index_reg_valid_sib                                                   (),
        .o_index_reg_index_sib                                                   (),
        .o_base_reg_valid_sib                                                    (),
        .o_base_reg_index_sib                                                    (),
        .o_disp_size_1b_sib                                                      (),
        .o_disp_size_4b_sib                                                      (),
        .o_ea_undefined                                                          (),
        .o_disp_value                                                            (operand_disp_value),
        .o_imm_value                                                             (operand_imm_value),
        .o_consume_byte_count                                                    (operand_consume_byte_count),
        .o_decode_error                                                          (operand_decode_error),
        .i_opcode_x86_AAA_ASCII_adjust_after_add                                 (opcode_aaa),
        .i_opcode_x86_AAD_ASCII_AX_before_div                                    (opcode_aad),
        .i_opcode_x86_AAM_ASCII_AX_after_mul                                     (opcode_aam),
        .i_opcode_x86_AAS_ASCII_adjust_after_sub                                 (opcode_aas),
        .i_opcode_x86_ADC_reg_to_reg_mem                                         (opcode_adc_reg_to_reg_mem),
        .i_opcode_x86_ADC_reg_mem_to_reg                                         (opcode_adc_reg_mem_to_reg),
        .i_opcode_x86_ADC_imm_to_reg_mem                                         (opcode_adc_imm_to_reg_mem),
        .i_opcode_x86_ADC_imm_to_acc                                             (opcode_adc_imm_to_acc),
        .i_opcode_x86_ADD_reg_to_reg_mem                                         (opcode_add_reg_to_reg_mem),
        .i_opcode_x86_ADD_reg_mem_to_reg                                         (opcode_add_reg_mem_to_reg),
        .i_opcode_x86_ADD_imm_to_reg_mem                                         (opcode_add_imm_to_reg_mem),
        .i_opcode_x86_ADD_imm_to_acc                                             (opcode_add_imm_to_acc),
        .i_opcode_x86_AND_reg_to_reg_mem                                         (opcode_and_reg_to_reg_mem),
        .i_opcode_x86_AND_reg_mem_to_reg                                         (opcode_and_reg_mem_to_reg),
        .i_opcode_x86_AND_imm_to_reg_mem                                         (opcode_and_imm_to_reg_mem),
        .i_opcode_x86_AND_imm_to_acc                                             (opcode_and_imm_to_acc),
        .i_opcode_x86_ARPL_adjust_RPL_field_of_selector                          (opcode_arpl),
        .i_opcode_x86_BOUND_check_array_against_bounds                           (opcode_bound),
        .i_opcode_x86_BSF_bit_scan_forward                                       (opcode_bsf),
        .i_opcode_x86_BSR_bit_scan_reverse                                       (opcode_bsr),
        .i_opcode_x86_BSWAP_byte_swap                                            (opcode_bswap),
        .i_opcode_x86_BT_reg_mem_with_imm                                        (opcode_bt_imm),
        .i_opcode_x86_BT_reg_mem_with_reg                                        (opcode_bt_reg),
        .i_opcode_x86_BTC_reg_mem_with_imm                                       (opcode_btc_imm),
        .i_opcode_x86_BTC_reg_mem_with_reg                                       (opcode_btc_reg),
        .i_opcode_x86_BTR_reg_mem_with_imm                                       (opcode_btr_imm),
        .i_opcode_x86_BTR_reg_mem_with_reg                                       (opcode_btr_reg),
        .i_opcode_x86_BTS_reg_mem_with_imm                                       (opcode_bts_imm),
        .i_opcode_x86_BTS_reg_mem_with_reg                                       (opcode_bts_reg),
        .i_opcode_x86_CALL_in_same_segment_direct                                (opcode_call_near_direct),
        .i_opcode_x86_CALL_in_same_segment_indirect                              (opcode_call_near_indirect),
        .i_opcode_x86_CALL_in_other_segment_direct                               (opcode_call_far_direct),
        .i_opcode_x86_CALL_in_other_segment_indirect                             (opcode_call_far_indirect),
        .i_opcode_x86_CBW_convert_byte_to_word                                   (opcode_cbw),
        .i_opcode_x86_CDQ_convert_double_word_to_quad_word                       (opcode_cdq),
        .i_opcode_x86_CLC_carry                                                  (opcode_clc),
        .i_opcode_x86_CLD_dir                                                    (opcode_cld),
        .i_opcode_x86_CLI_int_en                                                 (opcode_cli),
        .i_opcode_x86_CLTS_clear_task_switched_flag                              (opcode_clts),
        .i_opcode_x86_CMC_carry                                                  (opcode_cmc),
        .i_opcode_x86_CMP_mem_with_reg                                           (opcode_cmp_mem_reg),
        .i_opcode_x86_CMP_reg_with_mem                                           (opcode_cmp_reg_mem),
        .i_opcode_x86_CMP_imm_with_reg_mem                                       (opcode_cmp_imm_reg_mem),
        .i_opcode_x86_CMP_imm_with_acc                                           (opcode_cmp_imm_acc),
        .i_opcode_x86_CMPS_compare_string_operands                               (opcode_cmps),
        .i_opcode_x86_CMPXCHG_compare_and_exchange                               (opcode_cmpxchg),
        .i_opcode_x86_CPUID_CPU_identification                                   (opcode_cpuid),
        .i_opcode_x86_CWD_convert_word_to_double                                 (opcode_cwd),
        .i_opcode_x86_CWDE_convert_word_to_double                                (opcode_cwde),
        .i_opcode_x86_DAA_decimal_adjust_AL_after_add                            (opcode_daa),
        .i_opcode_x86_DAS_decimal_adjust_AL_after_sub                            (opcode_das),
        .i_opcode_x86_DEC_reg_mem                                                (opcode_dec_reg_mem),
        .i_opcode_x86_DEC_reg                                                    (opcode_dec_reg),
        .i_opcode_x86_DIV_acc_by_reg_mem                                         (opcode_div),
        .i_opcode_x86_ENTER_enter_procedure                                      (opcode_enter),
        .i_opcode_x86_HLT_halt                                                   (opcode_hlt),
        .i_opcode_x86_IDIV_acc_by_reg_mem                                        (opcode_idiv),
        .i_opcode_x86_IMUL_acc_with_reg_mem                                      (opcode_imul_acc),
        .i_opcode_x86_IMUL_reg_with_reg_mem                                      (opcode_imul_reg),
        .i_opcode_x86_IMUL_reg_mem_with_imm_to_reg                               (opcode_imul_imm),
        .i_opcode_x86_IN_port_fixed                                              (opcode_in_fixed),
        .i_opcode_x86_IN_port_variable                                           (opcode_in_var),
        .i_opcode_x86_INC_reg_mem                                                (opcode_inc_reg_mem),
        .i_opcode_x86_INC_reg                                                    (opcode_inc_reg),
        .i_opcode_x86_INS_input_from_DX_port                                     (opcode_ins),
        .i_opcode_x86_INT_interrupt_type_n                                       (opcode_int_n),
        .i_opcode_x86_INT_interrupt_type_3                                       (opcode_int_3),
        .i_opcode_x86_INT_interrupt_type_4                                       (opcode_int_4),
        .i_opcode_x86_INVD_invalidate_cache                                      (opcode_invd),
        .i_opcode_x86_INVLPG_invalidate_TLB_entry                                (opcode_invlpg),
        .i_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size (opcode_invpcid),
        .i_opcode_x86_IRET_interrupt_return                                      (opcode_iret),
        .i_opcode_x86_Jcc_jump_if_cond_is_met_8_bit_disp                         (opcode_jcc_short),
        .i_opcode_x86_Jcc_jump_if_cond_is_met_full_disp                          (opcode_jcc_near),
        .i_opcode_x86_JCXZ_jump_on_CX_zero                                       (opcode_jcxz),
        .i_opcode_x86_JMP_to_same_segment_short                                  (opcode_jmp_short),
        .i_opcode_x86_JMP_to_same_segment_direct                                 (opcode_jmp_near_direct),
        .i_opcode_x86_JMP_to_same_segment_indirect                               (opcode_jmp_near_indirect),
        .i_opcode_x86_JMP_to_other_segment_direct                                (opcode_jmp_far_direct),
        .i_opcode_x86_JMP_to_other_segment_indirect                              (opcode_jmp_far_indirect),
        .i_opcode_x86_LAHF_load_flags_to_ah                                      (opcode_lahf),
        .i_opcode_x86_LAR_load_access_rights_byte                                (opcode_lar),
        .i_opcode_x86_LDS_load_pointer_to_DS                                     (opcode_lds),
        .i_opcode_x86_LEA_load_effective_address_to_reg                          (opcode_lea),
        .i_opcode_x86_LEAVE_high_level_procedure_exit                            (opcode_leave),
        .i_opcode_x86_LES_load_pointer_to_ES                                     (opcode_les),
        .i_opcode_x86_LFS_load_pointer_to_FS                                     (opcode_lfs),
        .i_opcode_x86_LGDT_load_global_descriptor_table_reg                      (opcode_lgdt),
        .i_opcode_x86_LGS_load_pointer_to_GS                                     (opcode_lgs),
        .i_opcode_x86_LIDT_load_interrupt_descriptor_table_reg                   (opcode_lidt),
        .i_opcode_x86_LLDT_load_local_descriptor_table_reg                       (opcode_lldt),
        .i_opcode_x86_LMSW_load_status_word                                      (opcode_lmsw),
        .i_opcode_x86_LODS_load_string_operand                                   (opcode_lods),
        .i_opcode_x86_LOOP_count                                                 (opcode_loop),
        .i_opcode_x86_LOOPZ_count_while_zero                                     (opcode_loopz),
        .i_opcode_x86_LOOPNZ_count_while_not_zero                                (opcode_loopnz),
        .i_opcode_x86_LSL_load_segment_limit                                     (opcode_lsl),
        .i_opcode_x86_LSS_load_pointer_to_SS                                     (opcode_lss),
        .i_opcode_x86_LTR_load_task_register                                     (opcode_ltr),
        .i_opcode_x86_MOV_reg_to_reg_mem                                         (opcode_mov_reg_to_reg_mem),
        .i_opcode_x86_MOV_reg_mem_to_reg                                         (opcode_mov_reg_mem_to_reg),
        .i_opcode_x86_MOV_imm_to_reg_mem                                         (opcode_mov_imm_to_reg_mem),
        .i_opcode_x86_MOV_imm_to_reg                                             (opcode_mov_imm_to_reg),
        .i_opcode_x86_MOV_mem_to_acc                                             (opcode_mov_mem_to_acc),
        .i_opcode_x86_MOV_acc_to_mem                                             (opcode_mov_acc_to_mem),
        .i_opcode_x86_MOV_CR_from_reg                                            (opcode_mov_cr_from_reg),
        .i_opcode_x86_MOV_reg_from_CR                                            (opcode_mov_reg_from_cr),
        .i_opcode_x86_MOV_DR_from_reg                                            (opcode_mov_dr_from_reg),
        .i_opcode_x86_MOV_reg_from_DR                                            (opcode_mov_reg_from_dr),
        .i_opcode_x86_MOV_TR_from_reg                                            (opcode_mov_tr_from_reg),
        .i_opcode_x86_MOV_reg_from_TR                                            (opcode_mov_reg_from_tr),
        .i_opcode_x86_MOV_reg_mem_to_sreg                                        (opcode_mov_reg_mem_to_sreg),
        .i_opcode_x86_MOV_sreg_to_reg_mem                                        (opcode_mov_sreg_to_reg_mem),
        .i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg        (opcode_movbe_mem_reg),
        .i_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem        (opcode_movbe_reg_mem),
        .i_opcode_x86_MOVS_move_data_from_string_to_string                       (opcode_movs),
        .i_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg                 (opcode_movsx),
        .i_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg                 (opcode_movzx),
        .i_opcode_x86_MUL_acc_with_reg_mem                                       (opcode_mul),
        .i_opcode_x86_NEG_two_s_complement_negation                              (opcode_neg),
        .i_opcode_x86_NOP_no_operation                                           (opcode_nop),
        .i_opcode_x86_NOP_no_operation_multi_byte                                (opcode_nop_multibyte),
        .i_opcode_x86_NOT_one_s_complement_negation                              (opcode_not),
        .i_opcode_x86_OR_reg_to_reg_mem                                          (opcode_or_reg_to_reg_mem),
        .i_opcode_x86_OR_reg_mem_to_reg                                          (opcode_or_reg_mem_to_reg),
        .i_opcode_x86_OR_imm_to_reg_mem                                          (opcode_or_imm_to_reg_mem),
        .i_opcode_x86_OR_imm_to_acc                                              (opcode_or_imm_to_acc),
        .i_opcode_x86_OUT_port_fixed                                             (opcode_out_fixed),
        .i_opcode_x86_OUT_port_variable                                          (opcode_out_var),
        .i_opcode_x86_POP_reg_mem                                                (opcode_pop_reg_mem),
        .i_opcode_x86_POP_reg                                                    (opcode_pop_reg),
        .i_opcode_x86_POP_sreg_2                                                 (opcode_pop_sreg_2),
        .i_opcode_x86_POP_sreg_3                                                 (opcode_pop_sreg_3),
        .i_opcode_x86_POPA_popa_gpr                                              (opcode_popa),
        .i_opcode_x86_POPF_popf_flags                                            (opcode_popf),
        .i_opcode_x86_PUSH_reg_mem                                               (opcode_push_reg_mem),
        .i_opcode_x86_PUSH_reg                                                   (opcode_push_reg),
        .i_opcode_x86_PUSH_sreg_2                                                (opcode_push_sreg_2),
        .i_opcode_x86_PUSH_sreg_3                                                (opcode_push_sreg_3),
        .i_opcode_x86_PUSH_imm                                                   (opcode_push_imm),
        .i_opcode_x86_PUSH_pusha_gpr                                             (opcode_pusha),
        .i_opcode_x86_PUSHF_pushf_flags                                          (opcode_pushf),
        .i_opcode_x86_RCL_reg_mem_by_1                                           (opcode_rcl_1),
        .i_opcode_x86_RCL_reg_mem_by_CL                                          (opcode_rcl_cl),
        .i_opcode_x86_RCL_reg_mem_by_imm                                         (opcode_rcl_imm),
        .i_opcode_x86_RCR_reg_mem_by_1                                           (opcode_rcr_1),
        .i_opcode_x86_RCR_reg_mem_by_CL                                          (opcode_rcr_cl),
        .i_opcode_x86_RCR_reg_mem_by_imm                                         (opcode_rcr_imm),
        .i_opcode_x86_RDMSR_read_from_model_specific_reg                         (opcode_rdmsr),
        .i_opcode_x86_RDPMC_read_performance_monitoring_counters                 (opcode_rdpmc),
        .i_opcode_x86_RDTSC_read_time_stamp_counter                              (opcode_rdtsc),
        .i_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id             (opcode_rdtscp),
        .i_opcode_x86_RET_ret_near                                               (opcode_ret_near),
        .i_opcode_x86_RET_ret_near_imm                                           (opcode_ret_near_imm),
        .i_opcode_x86_RET_ret_far                                                (opcode_ret_far),
        .i_opcode_x86_RET_ret_far_imm                                            (opcode_ret_far_imm),
        .i_opcode_x86_ROL_reg_mem_by_1                                           (opcode_rol_1),
        .i_opcode_x86_ROL_reg_mem_by_CL                                          (opcode_rol_cl),
        .i_opcode_x86_ROL_reg_mem_by_imm                                         (opcode_rol_imm),
        .i_opcode_x86_ROR_reg_mem_by_1                                           (opcode_ror_1),
        .i_opcode_x86_ROR_reg_mem_by_CL                                          (opcode_ror_cl),
        .i_opcode_x86_ROR_reg_mem_by_imm                                         (opcode_ror_imm),
        .i_opcode_x86_RSM_resume_from_system_management_mode                     (opcode_rsm),
        .i_opcode_x86_SAHF_store_ah_to_flags                                     (opcode_sahf),
        .i_opcode_x86_SAR_reg_mem_by_1                                           (opcode_sar_1),
        .i_opcode_x86_SAR_reg_mem_by_CL                                          (opcode_sar_cl),
        .i_opcode_x86_SAR_reg_mem_by_imm                                         (opcode_sar_imm),
        .i_opcode_x86_SBB_reg_to_reg_mem                                         (opcode_sbb_reg_to_reg_mem),
        .i_opcode_x86_SBB_reg_mem_to_reg                                         (opcode_sbb_reg_mem_to_reg),
        .i_opcode_x86_SBB_imm_to_reg_mem                                         (opcode_sbb_imm_to_reg_mem),
        .i_opcode_x86_SBB_imm_to_acc                                             (opcode_sbb_imm_to_acc),
        .i_opcode_x86_SCAS_scan_string                                           (opcode_scas),
        .i_opcode_x86_SETcc_byte_set_on_condition                                (opcode_setcc),
        .i_opcode_x86_SHL_reg_mem_by_1                                           (opcode_shl_1),
        .i_opcode_x86_SHL_reg_mem_by_CL                                          (opcode_shl_cl),
        .i_opcode_x86_SHL_reg_mem_by_imm                                         (opcode_shl_imm),
        .i_opcode_x86_SHLD_reg_mem_by_imm                                        (opcode_shld_imm),
        .i_opcode_x86_SHLD_reg_mem_by_CL                                         (opcode_shld_cl),
        .i_opcode_x86_SHR_reg_mem_by_1                                           (opcode_shr_1),
        .i_opcode_x86_SHR_reg_mem_by_CL                                          (opcode_shr_cl),
        .i_opcode_x86_SHR_reg_mem_by_imm                                         (opcode_shr_imm),
        .i_opcode_x86_SHRD_reg_mem_by_imm                                        (opcode_shrd_imm),
        .i_opcode_x86_SHRD_reg_mem_by_CL                                         (opcode_shrd_cl),
        .i_opcode_x86_SIDT_store_interrupt_descriptor_table_register             (opcode_sidt),
        .i_opcode_x86_SLDT_store_local_descriptor_table_register                 (opcode_sldt),
        .i_opcode_x86_SMSW_store_machine_status_word                             (opcode_smsw),
        .i_opcode_x86_STC_set_carry_flag                                         (opcode_stc),
        .i_opcode_x86_STD_set_direction_flag                                     (opcode_std),
        .i_opcode_x86_STI_set_interrupt_enable_flag                              (opcode_sti),
        .i_opcode_x86_STOS_store_string_data                                     (opcode_stos),
        .i_opcode_x86_STR_store_task_register                                    (opcode_str),
        .i_opcode_x86_SUB_reg_to_reg_mem                                         (opcode_sub_reg_to_reg_mem),
        .i_opcode_x86_SUB_reg_mem_to_reg                                         (opcode_sub_reg_mem_to_reg),
        .i_opcode_x86_SUB_imm_to_reg_mem                                         (opcode_sub_imm_to_reg_mem),
        .i_opcode_x86_SUB_imm_to_acc                                             (opcode_sub_imm_to_acc),
        .i_opcode_x86_TEST_reg_mem_and_reg                                       (opcode_test_reg_mem),
        .i_opcode_x86_TEST_imm_and_reg_mem                                       (opcode_test_imm_reg_mem),
        .i_opcode_x86_TEST_imm_and_acc                                           (opcode_test_imm_acc),
        .i_opcode_x86_UD0_undefined_instruction                                  (opcode_ud0),
        .i_opcode_x86_UD1_undefined_instruction                                  (opcode_ud1),
        .i_opcode_x86_UD2_undefined_instruction                                  (opcode_ud2),
        .i_opcode_x86_VERR_verify_a_segment_for_reading                          (opcode_verr),
        .i_opcode_x86_VERW_verify_a_segment_for_writing                          (opcode_verw),
        .i_opcode_x86_WAIT_wait                                                  (opcode_wait),
        .i_opcode_x86_WBINVD_writeback_and_invalidate_data_cache                 (opcode_wbinvd),
        .i_opcode_x86_WRMSR_write_to_model_specific_register                     (opcode_wrmsr),
        .i_opcode_x86_XADD_exchange_and_add                                      (opcode_xadd),
        .i_opcode_x86_XCHG_reg_mem_with_reg                                      (opcode_xchg_reg_mem),
        .i_opcode_x86_XCHG_reg_with_acc_short                                    (opcode_xchg_acc),
        .i_opcode_x86_XLAT_table_look_up_translation                             (opcode_xlat),
        .i_opcode_x86_XOR_reg_to_reg_mem                                         (opcode_xor_reg_to_reg_mem),
        .i_opcode_x86_XOR_reg_mem_to_reg                                         (opcode_xor_reg_mem_to_reg),
        .i_opcode_x86_XOR_imm_to_reg_mem                                         (opcode_xor_imm_to_reg_mem),
        .i_opcode_x86_XOR_imm_to_acc                                             (opcode_xor_imm_to_acc)
    );
    /* verilator lint_on PINCONNECTEMPTY */
    /* verilator lint_on PINMISSING */

    // ============================================================
    // MMX / SSE sub-opcode encoders and store-direction detection
    // ============================================================
    logic [ 7: 0] opcode_byte1;
    logic         opcode_modrm_reg3;
    assign opcode_byte1      = opcode_instruction_bytes[1];
    assign opcode_modrm_reg3 = (opcode_instruction_bytes[2][5: 3] == 3'b011);

    // Functional block: Map the decoded MMX opcode to a compact 6-bit execution suboperation index.
    always_comb begin
        o_mmx_subop = 6'd0;
        if (opcode_mmx_MOVQ_move_64_bit) o_mmx_subop = 6'd0;
        else if (opcode_mmx_MOVD_move_32_bit) o_mmx_subop = 6'd1;
        else if (opcode_mmx_PADDB_add_packed_8_bit) o_mmx_subop = 6'd2;
        else if (opcode_mmx_PADDW_add_packed_16_bit) o_mmx_subop = 6'd3;
        else if (opcode_mmx_PADDD_add_packed_32_bit) o_mmx_subop = 6'd4;
        else if (opcode_mmx_PADDQ_add_packed_64_bit) o_mmx_subop = 6'd5;
        else if (opcode_mmx_PSUBB_subtract_packed_8_bit) o_mmx_subop = 6'd6;
        else if (opcode_mmx_PSUBW_subtract_packed_16_bit) o_mmx_subop = 6'd7;
        else if (opcode_mmx_PSUBD_subtract_packed_32_bit) o_mmx_subop = 6'd8;
        else if (opcode_mmx_PSUBQ_subtract_packed_64_bit) o_mmx_subop = 6'd9;
        else if (opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation) o_mmx_subop = 6'd10;
        else if (opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation) o_mmx_subop = 6'd11;
        else if (opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation) o_mmx_subop = 6'd12;
        else if (opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation) o_mmx_subop = 6'd13;
        else if (opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation) o_mmx_subop = 6'd14;
        else if (opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation) o_mmx_subop = 6'd15;
        else if (opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation) o_mmx_subop = 6'd16;
        else if (opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation) o_mmx_subop = 6'd17;
        else if (opcode_mmx_PMULLW_multiply_packed_16_bit_low) o_mmx_subop = 6'd18;
        else if (opcode_mmx_PMULHW_multiply_packed_16_bit_high) o_mmx_subop = 6'd19;
        else if (opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit) o_mmx_subop = 6'd20;
        else if (opcode_mmx_PCMPEQB_compare_packed_8_bit_equal) o_mmx_subop = 6'd21;
        else if (opcode_mmx_PCMPEQW_compare_packed_16_bit_equal) o_mmx_subop = 6'd22;
        else if (opcode_mmx_PCMPEQD_compare_packed_32_bit_equal) o_mmx_subop = 6'd23;
        else if (opcode_mmx_PCMPGTB_compare_packed_8_bit_greater) o_mmx_subop = 6'd24;
        else if (opcode_mmx_PCMPGTW_compare_packed_16_bit_greater) o_mmx_subop = 6'd25;
        else if (opcode_mmx_PCMPGTD_compare_packed_32_bit_greater) o_mmx_subop = 6'd26;
        else if (opcode_mmx_PAND_bitwise_and) o_mmx_subop = 6'd27;
        else if (opcode_mmx_PANDN_bitwise_and_not) o_mmx_subop = 6'd28;
        else if (opcode_mmx_POR_bitwise_or) o_mmx_subop = 6'd29;
        else if (opcode_mmx_PXOR_bitwise_xor) o_mmx_subop = 6'd30;
        else if (opcode_mmx_PSLLW_shift_left_logical_packed_16_bit) o_mmx_subop = 6'd31;
        else if (opcode_mmx_PSLLD_shift_left_logical_packed_32_bit) o_mmx_subop = 6'd32;
        else if (opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit) o_mmx_subop = 6'd33;
        else if (opcode_mmx_PSRLW_shift_right_logical_packed_16_bit) o_mmx_subop = 6'd34;
        else if (opcode_mmx_PSRLD_shift_right_logical_packed_32_bit) o_mmx_subop = 6'd35;
        else if (opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit) o_mmx_subop = 6'd36;
        else if (opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit) o_mmx_subop = 6'd37;
        else if (opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit) o_mmx_subop = 6'd38;
        else if (opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm) o_mmx_subop = 6'd39;
        else if (opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm) o_mmx_subop = 6'd40;
        else if (opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm) o_mmx_subop = 6'd41;
        else if (opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm) o_mmx_subop = 6'd42;
        else if (opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm) o_mmx_subop = 6'd43;
        else if (opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm) o_mmx_subop = 6'd44;
        else if (opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm) o_mmx_subop = 6'd45;
        else if (opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm) o_mmx_subop = 6'd46;
        else if (opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8) o_mmx_subop = 6'd47;
        else if (opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16) o_mmx_subop = 6'd48;
        else if (opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8) o_mmx_subop = 6'd49;
        else if (opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16) o_mmx_subop = 6'd50;
        else if (opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32) o_mmx_subop = 6'd51;
        else if (opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64) o_mmx_subop = 6'd52;
        else if (opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16) o_mmx_subop = 6'd53;
        else if (opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32) o_mmx_subop = 6'd54;
        else if (opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64) o_mmx_subop = 6'd55;
        else if (opcode_mmx_emms) o_mmx_subop = 6'd56;
    end

    assign o_mmx_mem_store = (opcode_byte1 == 8'h7F) | (opcode_byte1 == 8'h7E);

    // Functional block: Map the decoded SSE opcode to a compact 8-bit execution suboperation index.
    always_comb begin
        o_sse_subop = 8'd0;
        if (opcode_sse_MOVAPS) o_sse_subop = 8'd0;
        else if (opcode_sse_MOVUPS) o_sse_subop = 8'd1;
        else if (opcode_sse_MOVSS) o_sse_subop = 8'd2;
        else if (opcode_sse_MOVLPS) o_sse_subop = 8'd3;
        else if (opcode_sse_MOVHPS) o_sse_subop = 8'd4;
        else if (opcode_sse_MOVHLPS) o_sse_subop = 8'd5;
        else if (opcode_sse_MOVLHPS) o_sse_subop = 8'd6;
        else if (opcode_sse_MOVNTPS) o_sse_subop = 8'd7;
        else if (opcode_sse_MOVMSKPS) o_sse_subop = 8'd8;
        else if (opcode_sse_ADDPS) o_sse_subop = 8'd9;
        else if (opcode_sse_ADDSS) o_sse_subop = 8'd10;
        else if (opcode_sse_SUBPS) o_sse_subop = 8'd11;
        else if (opcode_sse_SUBSS) o_sse_subop = 8'd12;
        else if (opcode_sse_MULPS) o_sse_subop = 8'd13;
        else if (opcode_sse_MULSS) o_sse_subop = 8'd14;
        else if (opcode_sse_DIVPS) o_sse_subop = 8'd15;
        else if (opcode_sse_DIVSS) o_sse_subop = 8'd16;
        else if (opcode_sse_SQRTPS) o_sse_subop = 8'd17;
        else if (opcode_sse_SQRTSS) o_sse_subop = 8'd18;
        else if (opcode_sse_RCPPS) o_sse_subop = 8'd19;
        else if (opcode_sse_RCPSS) o_sse_subop = 8'd20;
        else if (opcode_sse_RSQRTPS) o_sse_subop = 8'd21;
        else if (opcode_sse_RSQRTSS) o_sse_subop = 8'd22;
        else if (opcode_sse_MAXPS) o_sse_subop = 8'd23;
        else if (opcode_sse_MAXSS) o_sse_subop = 8'd24;
        else if (opcode_sse_MINPS) o_sse_subop = 8'd25;
        else if (opcode_sse_MINSS) o_sse_subop = 8'd26;
        else if (opcode_sse_CMPPS) o_sse_subop = 8'd27;
        else if (opcode_sse_CMPSS) o_sse_subop = 8'd28;
        else if (opcode_sse_COMISS) o_sse_subop = 8'd29;
        else if (opcode_sse_UCOMISS) o_sse_subop = 8'd30;
        else if (opcode_sse_ANDPS) o_sse_subop = 8'd31;
        else if (opcode_sse_ANDNPS) o_sse_subop = 8'd32;
        else if (opcode_sse_ORPS) o_sse_subop = 8'd33;
        else if (opcode_sse_XORPS) o_sse_subop = 8'd34;
        else if (opcode_sse_UNPCKLPS) o_sse_subop = 8'd35;
        else if (opcode_sse_UNPCKHPS) o_sse_subop = 8'd36;
        else if (opcode_sse_SHUFPS) o_sse_subop = 8'd37;
        else if (opcode_sse_CVTPI2PS) o_sse_subop = 8'd38;
        else if (opcode_sse_CVTSI2SS) o_sse_subop = 8'd39;
        else if (opcode_sse_CVTTPS2PI) o_sse_subop = 8'd40;
        else if (opcode_sse_CVTTSS2SI) o_sse_subop = 8'd41;
        else if (opcode_sse_CVTPS2PI) o_sse_subop = 8'd42;
        else if (opcode_sse_CVTSS2SI) o_sse_subop = 8'd43;
        else if (opcode_sse_PAVGB) o_sse_subop = 8'd44;
        else if (opcode_sse_PAVGW) o_sse_subop = 8'd45;
        else if (opcode_sse_PEXTRW) o_sse_subop = 8'd46;
        else if (opcode_sse_PINSRW) o_sse_subop = 8'd47;
        else if (opcode_sse_PMINUB) o_sse_subop = 8'd48;
        else if (opcode_sse_PMINSW) o_sse_subop = 8'd49;
        else if (opcode_sse_PMAXUB) o_sse_subop = 8'd50;
        else if (opcode_sse_PMAXSW) o_sse_subop = 8'd51;
        else if (opcode_sse_PMOVMSKB) o_sse_subop = 8'd52;
        else if (opcode_sse_PMULHUW) o_sse_subop = 8'd53;
        else if (opcode_sse_PSADBW) o_sse_subop = 8'd54;
        else if (opcode_sse_MASKMOVQ) o_sse_subop = 8'd55;
        else if (opcode_sse_PSHUFW) o_sse_subop = 8'd56;
        else if (opcode_sse_MOVNTQ) o_sse_subop = 8'd57;
        else if (opcode_sse_SFENCE) o_sse_subop = 8'd58;
        else if (opcode_sse_LDMXCSR) o_sse_subop = 8'd59;
        else if (opcode_sse_STMXCSR) o_sse_subop = 8'd60;
        else if (opcode_sse_PREFETCHNTA) o_sse_subop = 8'd61;
        else if (opcode_sse_PREFETCHT0) o_sse_subop = 8'd62;
        else if (opcode_sse_PREFETCHT1) o_sse_subop = 8'd63;
        else if (opcode_sse_PREFETCHT2) o_sse_subop = 8'd64;
    end

    assign o_sse_mem_store = (opcode_byte1 == 8'h29) | (opcode_byte1 == 8'h11) |
                             (opcode_byte1 == 8'h13) | (opcode_byte1 == 8'h17) |
                             (opcode_byte1 == 8'h2B) | (opcode_byte1 == 8'hE7) |
                             (opcode_byte1 == 8'hF7) |
                             ((opcode_byte1 == 8'hAE) & opcode_modrm_reg3);

endmodule
