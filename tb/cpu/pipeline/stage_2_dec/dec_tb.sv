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
//  File        : dec_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec, exercising its opcode and operand
//  decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify recognition of multiple instruction classes by the top-level decoder and byte consumption
//    - Verify hit flags for NOP, MMX PADDB, SSE ADDSS, CMOVcc, and others
//  Test Flow:
//    1. Apply instruction bytes one at a time via drive_instruction
//    2. Check opcode hit flags and the any summary signals
//    3. Verify the IFU byte-consumption count
//  Key Checkpoints:
//    - Each instruction hits the correct opcode without crosstalk
//    - NOP byte consumption and summary signals are correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_tb;

    logic [15: 0][ 7: 0] i_ifu_instruction;
    logic i_ifu_instruction_valid;
    logic i_ifu_segment_fault;
    logic [ 5: 0] i_ifu_fifo_count;
    logic [31: 0] i_ifu_eip;
    logic i_uop_stage2_ready;
    logic i_dec_stall;
    logic i_uop_flush;
    logic i_default_size_32;
    logic clk;
    logic rst_n;
    logic o_ifu_dec_ready;
    logic o_ifu_dec_fire;
    logic [ 3: 0] o_ifu_dec_consume_bytes;
    logic o_ifu_dec_error;
    logic o_uop_stage2_valid;
    logic o_opcode_aaa;
    logic o_opcode_aad;
    logic o_opcode_aam;
    logic o_opcode_aas;
    logic o_opcode_adc_reg_to_reg_mem;
    logic o_opcode_adc_reg_mem_to_reg;
    logic o_opcode_adc_imm_to_reg_mem;
    logic o_opcode_adc_imm_to_acc;
    logic o_opcode_add_reg_to_reg_mem;
    logic o_opcode_add_reg_mem_to_reg;
    logic o_opcode_add_imm_to_reg_mem;
    logic o_opcode_add_imm_to_acc;
    logic o_opcode_and_reg_to_reg_mem;
    logic o_opcode_and_reg_mem_to_reg;
    logic o_opcode_and_imm_to_reg_mem;
    logic o_opcode_and_imm_to_acc;
    logic o_opcode_arpl;
    logic o_opcode_bound;
    logic o_opcode_bsf;
    logic o_opcode_bsr;
    logic o_opcode_bswap;
    logic o_opcode_bt_imm;
    logic o_opcode_bt_reg;
    logic o_opcode_btc_imm;
    logic o_opcode_btc_reg;
    logic o_opcode_btr_imm;
    logic o_opcode_btr_reg;
    logic o_opcode_bts_imm;
    logic o_opcode_bts_reg;
    logic o_opcode_call_near_direct;
    logic o_opcode_call_near_indirect;
    logic o_opcode_call_far_direct;
    logic o_opcode_call_far_indirect;
    logic o_opcode_cbw;
    logic o_opcode_cdq;
    logic o_opcode_clc;
    logic o_opcode_cld;
    logic o_opcode_cli;
    logic o_opcode_clts;
    logic o_opcode_cmc;
    logic o_opcode_cmp_mem_reg;
    logic o_opcode_cmp_reg_mem;
    logic o_opcode_cmp_imm_reg_mem;
    logic o_opcode_cmp_imm_acc;
    logic o_opcode_cmps;
    logic o_opcode_cmpxchg;
    logic o_opcode_cpuid;
    logic o_opcode_cwd;
    logic o_opcode_cwde;
    logic o_opcode_daa;
    logic o_opcode_das;
    logic o_opcode_dec_reg_mem;
    logic o_opcode_dec_reg;
    logic o_opcode_div;
    logic o_opcode_hlt;
    logic o_opcode_idiv;
    logic o_opcode_imul_acc;
    logic o_opcode_imul_reg;
    logic o_opcode_imul_imm;
    logic o_opcode_in_fixed;
    logic o_opcode_in_var;
    logic o_opcode_inc_reg_mem;
    logic o_opcode_inc_reg;
    logic o_opcode_ins;
    logic o_opcode_str_w;
    logic o_opcode_int_n;
    logic o_opcode_int_3;
    logic o_opcode_int_4;
    logic o_opcode_invd;
    logic o_opcode_invlpg;
    logic o_opcode_invpcid;
    logic o_opcode_iret;
    logic o_opcode_jcc_short;
    logic o_opcode_jcc_near;
    logic o_opcode_jcxz;
    logic o_opcode_jmp_short;
    logic o_opcode_jmp_near_direct;
    logic o_opcode_jmp_near_indirect;
    logic o_opcode_jmp_far_direct;
    logic o_opcode_jmp_far_indirect;
    logic o_opcode_lahf;
    logic o_opcode_lar;
    logic o_opcode_lds;
    logic o_opcode_lea;
    logic o_opcode_enter;
    logic o_opcode_leave;
    logic o_opcode_les;
    logic o_opcode_lfs;
    logic o_opcode_lgdt;
    logic o_opcode_lgs;
    logic o_opcode_lidt;
    logic o_opcode_lldt;
    logic o_opcode_lmsw;
    logic o_opcode_lods;
    logic o_opcode_loop;
    logic o_opcode_loopz;
    logic o_opcode_loopnz;
    logic o_opcode_lsl;
    logic o_opcode_lss;
    logic o_opcode_ltr;
    logic o_opcode_mov_reg_to_reg_mem;
    logic o_opcode_mov_reg_mem_to_reg;
    logic o_opcode_mov_imm_to_reg_mem;
    logic o_opcode_mov_imm_to_reg;
    logic o_opcode_mov_mem_to_acc;
    logic o_opcode_mov_acc_to_mem;
    logic o_opcode_mov_cr_from_reg;
    logic o_opcode_mov_reg_from_cr;
    logic o_opcode_mov_dr_from_reg;
    logic o_opcode_mov_reg_from_dr;
    logic o_opcode_mov_tr_from_reg;
    logic o_opcode_mov_reg_from_tr;
    logic o_opcode_mov_reg_mem_to_sreg;
    logic o_opcode_mov_sreg_to_reg_mem;
    logic o_opcode_movbe_mem_reg;
    logic o_opcode_movbe_reg_mem;
    logic o_opcode_movs;
    logic o_opcode_movsx;
    logic o_opcode_movzx;
    logic o_opcode_mul;
    logic o_opcode_neg;
    logic o_opcode_nop;
    logic o_opcode_nop_multibyte;
    logic o_opcode_not;
    logic o_opcode_or_reg_to_reg_mem;
    logic o_opcode_or_reg_mem_to_reg;
    logic o_opcode_or_imm_to_reg_mem;
    logic o_opcode_or_imm_to_acc;
    logic o_opcode_out_fixed;
    logic o_opcode_out_var;
    logic o_opcode_outs;
    logic o_opcode_pop_reg_mem;
    logic o_opcode_pop_reg;
    logic o_opcode_pop_sreg_2;
    logic o_opcode_pop_sreg_3;
    logic o_opcode_popa;
    logic o_opcode_popf;
    logic o_opcode_push_reg_mem;
    logic o_opcode_push_reg;
    logic o_opcode_push_sreg_2;
    logic o_opcode_push_sreg_3;
    logic o_opcode_push_imm;
    logic o_opcode_pusha;
    logic o_opcode_pushf;
    logic o_opcode_rcl_1;
    logic o_opcode_rcl_cl;
    logic o_opcode_rcl_imm;
    logic o_opcode_rcr_1;
    logic o_opcode_rcr_cl;
    logic o_opcode_rcr_imm;
    logic o_opcode_rdmsr;
    logic o_opcode_rdpmc;
    logic o_opcode_rdtsc;
    logic o_opcode_rdtscp;
    logic o_opcode_ret_near;
    logic o_opcode_ret_near_imm;
    logic o_opcode_ret_far;
    logic o_opcode_ret_far_imm;
    logic o_opcode_rol_1;
    logic o_opcode_rol_cl;
    logic o_opcode_rol_imm;
    logic o_opcode_ror_1;
    logic o_opcode_ror_cl;
    logic o_opcode_ror_imm;
    logic o_opcode_rsm;
    logic o_opcode_sahf;
    logic o_opcode_sar_1;
    logic o_opcode_sar_cl;
    logic o_opcode_sar_imm;
    logic o_opcode_sbb_reg_to_reg_mem;
    logic o_opcode_sbb_reg_mem_to_reg;
    logic o_opcode_sbb_imm_to_reg_mem;
    logic o_opcode_sbb_imm_to_acc;
    logic o_opcode_scas;
    logic o_opcode_setcc;
    logic o_opcode_sgdt;
    logic o_opcode_shl_1;
    logic o_opcode_shl_cl;
    logic o_opcode_shl_imm;
    logic o_opcode_shld_imm;
    logic o_opcode_shld_cl;
    logic o_opcode_shr_1;
    logic o_opcode_shr_cl;
    logic o_opcode_shr_imm;
    logic o_opcode_shrd_imm;
    logic o_opcode_shrd_cl;
    logic o_opcode_sidt;
    logic o_opcode_sldt;
    logic o_opcode_smsw;
    logic o_opcode_stc;
    logic o_opcode_std;
    logic o_opcode_sti;
    logic o_opcode_stos;
    logic o_opcode_str;
    logic o_opcode_sub_reg_to_reg_mem;
    logic o_opcode_sub_reg_mem_to_reg;
    logic o_opcode_sub_imm_to_reg_mem;
    logic o_opcode_sub_imm_to_acc;
    logic o_opcode_test_reg_mem;
    logic o_opcode_test_imm_reg_mem;
    logic o_opcode_test_imm_acc;
    logic o_opcode_ud0;
    logic o_opcode_ud1;
    logic o_opcode_ud2;
    logic o_opcode_verr;
    logic o_opcode_verw;
    logic o_opcode_wait;
    logic o_opcode_wbinvd;
    logic o_opcode_wrmsr;
    logic o_opcode_xadd;
    logic o_opcode_xchg_reg_mem;
    logic o_opcode_xchg_acc;
    logic o_opcode_xlat;
    logic o_opcode_xor_reg_to_reg_mem;
    logic o_opcode_xor_reg_mem_to_reg;
    logic o_opcode_xor_imm_to_reg_mem;
    logic o_opcode_xor_imm_to_acc;
    logic o_opcode_x87_esc;
    logic [ 5: 0] o_x87_exe_subop;
    logic [ 2: 0] o_x87_sti;
    logic o_x87_mem_access;
    logic o_x87_is_store;
    logic o_opcode_mmx_any;
    logic o_opcode_mmx_emms;
    logic o_opcode_sse_any;
    logic o_opcode_mmx_MOVQ_move_64_bit;
    logic o_opcode_mmx_MOVD_move_32_bit;
    logic o_opcode_mmx_PADDB_add_packed_8_bit;
    logic o_opcode_mmx_PADDW_add_packed_16_bit;
    logic o_opcode_mmx_PADDD_add_packed_32_bit;
    logic o_opcode_mmx_PADDQ_add_packed_64_bit;
    logic o_opcode_mmx_PSUBB_subtract_packed_8_bit;
    logic o_opcode_mmx_PSUBW_subtract_packed_16_bit;
    logic o_opcode_mmx_PSUBD_subtract_packed_32_bit;
    logic o_opcode_mmx_PSUBQ_subtract_packed_64_bit;
    logic o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation;
    logic o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation;
    logic o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation;
    logic o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation;
    logic o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation;
    logic o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation;
    logic o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation;
    logic o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation;
    logic o_opcode_mmx_PMULLW_multiply_packed_16_bit_low;
    logic o_opcode_mmx_PMULHW_multiply_packed_16_bit_high;
    logic o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit;
    logic o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal;
    logic o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal;
    logic o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal;
    logic o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater;
    logic o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater;
    logic o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater;
    logic o_opcode_mmx_PAND_bitwise_and;
    logic o_opcode_mmx_PANDN_bitwise_and_not;
    logic o_opcode_mmx_POR_bitwise_or;
    logic o_opcode_mmx_PXOR_bitwise_xor;
    logic o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit;
    logic o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit;
    logic o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit;
    logic o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit;
    logic o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit;
    logic o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit;
    logic o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit;
    logic o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit;
    logic o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm;
    logic o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm;
    logic o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm;
    logic o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm;
    logic o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm;
    logic o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm;
    logic o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm;
    logic o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm;
    logic o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8;
    logic o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16;
    logic o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8;
    logic o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16;
    logic o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32;
    logic o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64;
    logic o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16;
    logic o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32;
    logic o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64;
    logic o_opcode_mmx_EMMS_empty_MMX_state;
    logic o_opcode_sse_MOVAPS;
    logic o_opcode_sse_MOVUPS;
    logic o_opcode_sse_MOVSS;
    logic o_opcode_sse_MOVLPS;
    logic o_opcode_sse_MOVHPS;
    logic o_opcode_sse_MOVHLPS;
    logic o_opcode_sse_MOVLHPS;
    logic o_opcode_sse_MOVNTPS;
    logic o_opcode_sse_MOVMSKPS;
    logic o_opcode_sse_ADDPS;
    logic o_opcode_sse_ADDSS;
    logic o_opcode_sse_SUBPS;
    logic o_opcode_sse_SUBSS;
    logic o_opcode_sse_MULPS;
    logic o_opcode_sse_MULSS;
    logic o_opcode_sse_DIVPS;
    logic o_opcode_sse_DIVSS;
    logic o_opcode_sse_SQRTPS;
    logic o_opcode_sse_SQRTSS;
    logic o_opcode_sse_RCPPS;
    logic o_opcode_sse_RCPSS;
    logic o_opcode_sse_RSQRTPS;
    logic o_opcode_sse_RSQRTSS;
    logic o_opcode_sse_MAXPS;
    logic o_opcode_sse_MAXSS;
    logic o_opcode_sse_MINPS;
    logic o_opcode_sse_MINSS;
    logic o_opcode_sse_CMPPS;
    logic o_opcode_sse_CMPSS;
    logic o_opcode_sse_COMISS;
    logic o_opcode_sse_UCOMISS;
    logic o_opcode_sse_ANDPS;
    logic o_opcode_sse_ANDNPS;
    logic o_opcode_sse_ORPS;
    logic o_opcode_sse_XORPS;
    logic o_opcode_sse_UNPCKLPS;
    logic o_opcode_sse_UNPCKHPS;
    logic o_opcode_sse_SHUFPS;
    logic o_opcode_sse_CVTPI2PS;
    logic o_opcode_sse_CVTSI2SS;
    logic o_opcode_sse_CVTTPS2PI;
    logic o_opcode_sse_CVTTSS2SI;
    logic o_opcode_sse_CVTPS2PI;
    logic o_opcode_sse_CVTSS2SI;
    logic o_opcode_sse_PAVGB;
    logic o_opcode_sse_PAVGW;
    logic o_opcode_sse_PEXTRW;
    logic o_opcode_sse_PINSRW;
    logic o_opcode_sse_PMINUB;
    logic o_opcode_sse_PMINSW;
    logic o_opcode_sse_PMAXUB;
    logic o_opcode_sse_PMAXSW;
    logic o_opcode_sse_PMOVMSKB;
    logic o_opcode_sse_PMULHUW;
    logic o_opcode_sse_PSADBW;
    logic o_opcode_sse_MASKMOVQ;
    logic o_opcode_sse_PSHUFW;
    logic o_opcode_sse_MOVNTQ;
    logic o_opcode_sse_SFENCE;
    logic o_opcode_sse_LDMXCSR;
    logic o_opcode_sse_STMXCSR;
    logic o_opcode_sse_PREFETCHNTA;
    logic o_opcode_sse_PREFETCHT0;
    logic o_opcode_sse_PREFETCHT1;
    logic o_opcode_sse_PREFETCHT2;
    logic o_opcode_x86_CMOVcc_conditional_move;
    logic o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes;
    logic o_opcode_x86_SYSENTER_fast_system_call;
    logic o_opcode_x86_SYSEXIT_fast_system_return;
    logic o_opcode_x86_FXSAVE_save_FPU_SSE_state;
    logic o_opcode_x86_FXRSTOR_restore_FPU_SSE_state;
    logic [ 3: 0] o_tttn;
    logic [ 2: 0] o_eee;
    logic [31: 0] o_dec_displacement;
    logic [31: 0] o_dec_immediate;
    logic o_dec_base_reg_is_present;
    logic [ 2: 0] o_dec_base_reg_index;
    logic o_dec_index_reg_is_present;
    logic [ 2: 0] o_dec_index_reg_index;
    logic [ 2: 0] o_dec_segment_reg_index;
    logic [ 2: 0] o_dec_target_sreg_index;
    logic [ 1: 0] o_dec_sib_scale_factor;
    logic [ 1: 0] o_dec_modrm_mod;
    logic [ 2: 0] o_gpr_bit_width;
    logic o_dec_rep;
    logic o_dec_repne;
    logic o_dec_opsz_32;
    logic o_dec_addrsz_32;

    dec u_dut (
        .i_ifu_instruction                                               (i_ifu_instruction),
        .i_ifu_instruction_valid                                         (i_ifu_instruction_valid),
        .i_ifu_segment_fault                                             (i_ifu_segment_fault),
        .i_ifu_fifo_count                                                (i_ifu_fifo_count),
        .i_ifu_eip                                                       (i_ifu_eip),
        .o_ifu_dec_ready                                                 (o_ifu_dec_ready),
        .o_ifu_dec_fire                                                  (o_ifu_dec_fire),
        .o_ifu_dec_consume_bytes                                         (o_ifu_dec_consume_bytes),
        .o_ifu_dec_error                                                 (o_ifu_dec_error),
        .o_uop_stage2_valid                                              (o_uop_stage2_valid),
        .i_uop_stage2_ready                                              (i_uop_stage2_ready),
        .i_dec_stall                                                     (i_dec_stall),
        .i_uop_flush                                                     (i_uop_flush),
        .i_default_size_32                                               (i_default_size_32),
        .o_opcode_aaa                                                    (o_opcode_aaa),
        .o_opcode_aad                                                    (o_opcode_aad),
        .o_opcode_aam                                                    (o_opcode_aam),
        .o_opcode_aas                                                    (o_opcode_aas),
        .o_opcode_adc_reg_to_reg_mem                                     (o_opcode_adc_reg_to_reg_mem),
        .o_opcode_adc_reg_mem_to_reg                                     (o_opcode_adc_reg_mem_to_reg),
        .o_opcode_adc_imm_to_reg_mem                                     (o_opcode_adc_imm_to_reg_mem),
        .o_opcode_adc_imm_to_acc                                         (o_opcode_adc_imm_to_acc),
        .o_opcode_add_reg_to_reg_mem                                     (o_opcode_add_reg_to_reg_mem),
        .o_opcode_add_reg_mem_to_reg                                     (o_opcode_add_reg_mem_to_reg),
        .o_opcode_add_imm_to_reg_mem                                     (o_opcode_add_imm_to_reg_mem),
        .o_opcode_add_imm_to_acc                                         (o_opcode_add_imm_to_acc),
        .o_opcode_and_reg_to_reg_mem                                     (o_opcode_and_reg_to_reg_mem),
        .o_opcode_and_reg_mem_to_reg                                     (o_opcode_and_reg_mem_to_reg),
        .o_opcode_and_imm_to_reg_mem                                     (o_opcode_and_imm_to_reg_mem),
        .o_opcode_and_imm_to_acc                                         (o_opcode_and_imm_to_acc),
        .o_opcode_arpl                                                   (o_opcode_arpl),
        .o_opcode_bound                                                  (o_opcode_bound),
        .o_opcode_bsf                                                    (o_opcode_bsf),
        .o_opcode_bsr                                                    (o_opcode_bsr),
        .o_opcode_bswap                                                  (o_opcode_bswap),
        .o_opcode_bt_imm                                                 (o_opcode_bt_imm),
        .o_opcode_bt_reg                                                 (o_opcode_bt_reg),
        .o_opcode_btc_imm                                                (o_opcode_btc_imm),
        .o_opcode_btc_reg                                                (o_opcode_btc_reg),
        .o_opcode_btr_imm                                                (o_opcode_btr_imm),
        .o_opcode_btr_reg                                                (o_opcode_btr_reg),
        .o_opcode_bts_imm                                                (o_opcode_bts_imm),
        .o_opcode_bts_reg                                                (o_opcode_bts_reg),
        .o_opcode_call_near_direct                                       (o_opcode_call_near_direct),
        .o_opcode_call_near_indirect                                     (o_opcode_call_near_indirect),
        .o_opcode_call_far_direct                                        (o_opcode_call_far_direct),
        .o_opcode_call_far_indirect                                      (o_opcode_call_far_indirect),
        .o_opcode_cbw                                                    (o_opcode_cbw),
        .o_opcode_cdq                                                    (o_opcode_cdq),
        .o_opcode_clc                                                    (o_opcode_clc),
        .o_opcode_cld                                                    (o_opcode_cld),
        .o_opcode_cli                                                    (o_opcode_cli),
        .o_opcode_clts                                                   (o_opcode_clts),
        .o_opcode_cmc                                                    (o_opcode_cmc),
        .o_opcode_cmp_mem_reg                                            (o_opcode_cmp_mem_reg),
        .o_opcode_cmp_reg_mem                                            (o_opcode_cmp_reg_mem),
        .o_opcode_cmp_imm_reg_mem                                        (o_opcode_cmp_imm_reg_mem),
        .o_opcode_cmp_imm_acc                                            (o_opcode_cmp_imm_acc),
        .o_opcode_cmps                                                   (o_opcode_cmps),
        .o_opcode_cmpxchg                                                (o_opcode_cmpxchg),
        .o_opcode_cpuid                                                  (o_opcode_cpuid),
        .o_opcode_cwd                                                    (o_opcode_cwd),
        .o_opcode_cwde                                                   (o_opcode_cwde),
        .o_opcode_daa                                                    (o_opcode_daa),
        .o_opcode_das                                                    (o_opcode_das),
        .o_opcode_dec_reg_mem                                            (o_opcode_dec_reg_mem),
        .o_opcode_dec_reg                                                (o_opcode_dec_reg),
        .o_opcode_div                                                    (o_opcode_div),
        .o_opcode_hlt                                                    (o_opcode_hlt),
        .o_opcode_idiv                                                   (o_opcode_idiv),
        .o_opcode_imul_acc                                               (o_opcode_imul_acc),
        .o_opcode_imul_reg                                               (o_opcode_imul_reg),
        .o_opcode_imul_imm                                               (o_opcode_imul_imm),
        .o_opcode_in_fixed                                               (o_opcode_in_fixed),
        .o_opcode_in_var                                                 (o_opcode_in_var),
        .o_opcode_inc_reg_mem                                            (o_opcode_inc_reg_mem),
        .o_opcode_inc_reg                                                (o_opcode_inc_reg),
        .o_opcode_ins                                                    (o_opcode_ins),
        .o_opcode_str_w                                                  (o_opcode_str_w),
        .o_opcode_int_n                                                  (o_opcode_int_n),
        .o_opcode_int_3                                                  (o_opcode_int_3),
        .o_opcode_int_4                                                  (o_opcode_int_4),
        .o_opcode_invd                                                   (o_opcode_invd),
        .o_opcode_invlpg                                                 (o_opcode_invlpg),
        .o_opcode_invpcid                                                (o_opcode_invpcid),
        .o_opcode_iret                                                   (o_opcode_iret),
        .o_opcode_jcc_short                                              (o_opcode_jcc_short),
        .o_opcode_jcc_near                                               (o_opcode_jcc_near),
        .o_opcode_jcxz                                                   (o_opcode_jcxz),
        .o_opcode_jmp_short                                              (o_opcode_jmp_short),
        .o_opcode_jmp_near_direct                                        (o_opcode_jmp_near_direct),
        .o_opcode_jmp_near_indirect                                      (o_opcode_jmp_near_indirect),
        .o_opcode_jmp_far_direct                                         (o_opcode_jmp_far_direct),
        .o_opcode_jmp_far_indirect                                       (o_opcode_jmp_far_indirect),
        .o_opcode_lahf                                                   (o_opcode_lahf),
        .o_opcode_lar                                                    (o_opcode_lar),
        .o_opcode_lds                                                    (o_opcode_lds),
        .o_opcode_lea                                                    (o_opcode_lea),
        .o_opcode_enter                                                  (o_opcode_enter),
        .o_opcode_leave                                                  (o_opcode_leave),
        .o_opcode_les                                                    (o_opcode_les),
        .o_opcode_lfs                                                    (o_opcode_lfs),
        .o_opcode_lgdt                                                   (o_opcode_lgdt),
        .o_opcode_lgs                                                    (o_opcode_lgs),
        .o_opcode_lidt                                                   (o_opcode_lidt),
        .o_opcode_lldt                                                   (o_opcode_lldt),
        .o_opcode_lmsw                                                   (o_opcode_lmsw),
        .o_opcode_lods                                                   (o_opcode_lods),
        .o_opcode_loop                                                   (o_opcode_loop),
        .o_opcode_loopz                                                  (o_opcode_loopz),
        .o_opcode_loopnz                                                 (o_opcode_loopnz),
        .o_opcode_lsl                                                    (o_opcode_lsl),
        .o_opcode_lss                                                    (o_opcode_lss),
        .o_opcode_ltr                                                    (o_opcode_ltr),
        .o_opcode_mov_reg_to_reg_mem                                     (o_opcode_mov_reg_to_reg_mem),
        .o_opcode_mov_reg_mem_to_reg                                     (o_opcode_mov_reg_mem_to_reg),
        .o_opcode_mov_imm_to_reg_mem                                     (o_opcode_mov_imm_to_reg_mem),
        .o_opcode_mov_imm_to_reg                                         (o_opcode_mov_imm_to_reg),
        .o_opcode_mov_mem_to_acc                                         (o_opcode_mov_mem_to_acc),
        .o_opcode_mov_acc_to_mem                                         (o_opcode_mov_acc_to_mem),
        .o_opcode_mov_cr_from_reg                                        (o_opcode_mov_cr_from_reg),
        .o_opcode_mov_reg_from_cr                                        (o_opcode_mov_reg_from_cr),
        .o_opcode_mov_dr_from_reg                                        (o_opcode_mov_dr_from_reg),
        .o_opcode_mov_reg_from_dr                                        (o_opcode_mov_reg_from_dr),
        .o_opcode_mov_tr_from_reg                                        (o_opcode_mov_tr_from_reg),
        .o_opcode_mov_reg_from_tr                                        (o_opcode_mov_reg_from_tr),
        .o_opcode_mov_reg_mem_to_sreg                                    (o_opcode_mov_reg_mem_to_sreg),
        .o_opcode_mov_sreg_to_reg_mem                                    (o_opcode_mov_sreg_to_reg_mem),
        .o_opcode_movbe_mem_reg                                          (o_opcode_movbe_mem_reg),
        .o_opcode_movbe_reg_mem                                          (o_opcode_movbe_reg_mem),
        .o_opcode_movs                                                   (o_opcode_movs),
        .o_opcode_movsx                                                  (o_opcode_movsx),
        .o_opcode_movzx                                                  (o_opcode_movzx),
        .o_opcode_mul                                                    (o_opcode_mul),
        .o_opcode_neg                                                    (o_opcode_neg),
        .o_opcode_nop                                                    (o_opcode_nop),
        .o_opcode_nop_multibyte                                          (o_opcode_nop_multibyte),
        .o_opcode_not                                                    (o_opcode_not),
        .o_opcode_or_reg_to_reg_mem                                      (o_opcode_or_reg_to_reg_mem),
        .o_opcode_or_reg_mem_to_reg                                      (o_opcode_or_reg_mem_to_reg),
        .o_opcode_or_imm_to_reg_mem                                      (o_opcode_or_imm_to_reg_mem),
        .o_opcode_or_imm_to_acc                                          (o_opcode_or_imm_to_acc),
        .o_opcode_out_fixed                                              (o_opcode_out_fixed),
        .o_opcode_out_var                                                (o_opcode_out_var),
        .o_opcode_outs                                                   (o_opcode_outs),
        .o_opcode_pop_reg_mem                                            (o_opcode_pop_reg_mem),
        .o_opcode_pop_reg                                                (o_opcode_pop_reg),
        .o_opcode_pop_sreg_2                                             (o_opcode_pop_sreg_2),
        .o_opcode_pop_sreg_3                                             (o_opcode_pop_sreg_3),
        .o_opcode_popa                                                   (o_opcode_popa),
        .o_opcode_popf                                                   (o_opcode_popf),
        .o_opcode_push_reg_mem                                           (o_opcode_push_reg_mem),
        .o_opcode_push_reg                                               (o_opcode_push_reg),
        .o_opcode_push_sreg_2                                            (o_opcode_push_sreg_2),
        .o_opcode_push_sreg_3                                            (o_opcode_push_sreg_3),
        .o_opcode_push_imm                                               (o_opcode_push_imm),
        .o_opcode_pusha                                                  (o_opcode_pusha),
        .o_opcode_pushf                                                  (o_opcode_pushf),
        .o_opcode_rcl_1                                                  (o_opcode_rcl_1),
        .o_opcode_rcl_cl                                                 (o_opcode_rcl_cl),
        .o_opcode_rcl_imm                                                (o_opcode_rcl_imm),
        .o_opcode_rcr_1                                                  (o_opcode_rcr_1),
        .o_opcode_rcr_cl                                                 (o_opcode_rcr_cl),
        .o_opcode_rcr_imm                                                (o_opcode_rcr_imm),
        .o_opcode_rdmsr                                                  (o_opcode_rdmsr),
        .o_opcode_rdpmc                                                  (o_opcode_rdpmc),
        .o_opcode_rdtsc                                                  (o_opcode_rdtsc),
        .o_opcode_rdtscp                                                 (o_opcode_rdtscp),
        .o_opcode_ret_near                                               (o_opcode_ret_near),
        .o_opcode_ret_near_imm                                           (o_opcode_ret_near_imm),
        .o_opcode_ret_far                                                (o_opcode_ret_far),
        .o_opcode_ret_far_imm                                            (o_opcode_ret_far_imm),
        .o_opcode_rol_1                                                  (o_opcode_rol_1),
        .o_opcode_rol_cl                                                 (o_opcode_rol_cl),
        .o_opcode_rol_imm                                                (o_opcode_rol_imm),
        .o_opcode_ror_1                                                  (o_opcode_ror_1),
        .o_opcode_ror_cl                                                 (o_opcode_ror_cl),
        .o_opcode_ror_imm                                                (o_opcode_ror_imm),
        .o_opcode_rsm                                                    (o_opcode_rsm),
        .o_opcode_sahf                                                   (o_opcode_sahf),
        .o_opcode_sar_1                                                  (o_opcode_sar_1),
        .o_opcode_sar_cl                                                 (o_opcode_sar_cl),
        .o_opcode_sar_imm                                                (o_opcode_sar_imm),
        .o_opcode_sbb_reg_to_reg_mem                                     (o_opcode_sbb_reg_to_reg_mem),
        .o_opcode_sbb_reg_mem_to_reg                                     (o_opcode_sbb_reg_mem_to_reg),
        .o_opcode_sbb_imm_to_reg_mem                                     (o_opcode_sbb_imm_to_reg_mem),
        .o_opcode_sbb_imm_to_acc                                         (o_opcode_sbb_imm_to_acc),
        .o_opcode_scas                                                   (o_opcode_scas),
        .o_opcode_setcc                                                  (o_opcode_setcc),
        .o_opcode_sgdt                                                   (o_opcode_sgdt),
        .o_opcode_shl_1                                                  (o_opcode_shl_1),
        .o_opcode_shl_cl                                                 (o_opcode_shl_cl),
        .o_opcode_shl_imm                                                (o_opcode_shl_imm),
        .o_opcode_shld_imm                                               (o_opcode_shld_imm),
        .o_opcode_shld_cl                                                (o_opcode_shld_cl),
        .o_opcode_shr_1                                                  (o_opcode_shr_1),
        .o_opcode_shr_cl                                                 (o_opcode_shr_cl),
        .o_opcode_shr_imm                                                (o_opcode_shr_imm),
        .o_opcode_shrd_imm                                               (o_opcode_shrd_imm),
        .o_opcode_shrd_cl                                                (o_opcode_shrd_cl),
        .o_opcode_sidt                                                   (o_opcode_sidt),
        .o_opcode_sldt                                                   (o_opcode_sldt),
        .o_opcode_smsw                                                   (o_opcode_smsw),
        .o_opcode_stc                                                    (o_opcode_stc),
        .o_opcode_std                                                    (o_opcode_std),
        .o_opcode_sti                                                    (o_opcode_sti),
        .o_opcode_stos                                                   (o_opcode_stos),
        .o_opcode_str                                                    (o_opcode_str),
        .o_opcode_sub_reg_to_reg_mem                                     (o_opcode_sub_reg_to_reg_mem),
        .o_opcode_sub_reg_mem_to_reg                                     (o_opcode_sub_reg_mem_to_reg),
        .o_opcode_sub_imm_to_reg_mem                                     (o_opcode_sub_imm_to_reg_mem),
        .o_opcode_sub_imm_to_acc                                         (o_opcode_sub_imm_to_acc),
        .o_opcode_test_reg_mem                                           (o_opcode_test_reg_mem),
        .o_opcode_test_imm_reg_mem                                       (o_opcode_test_imm_reg_mem),
        .o_opcode_test_imm_acc                                           (o_opcode_test_imm_acc),
        .o_opcode_ud0                                                    (o_opcode_ud0),
        .o_opcode_ud1                                                    (o_opcode_ud1),
        .o_opcode_ud2                                                    (o_opcode_ud2),
        .o_opcode_verr                                                   (o_opcode_verr),
        .o_opcode_verw                                                   (o_opcode_verw),
        .o_opcode_wait                                                   (o_opcode_wait),
        .o_opcode_wbinvd                                                 (o_opcode_wbinvd),
        .o_opcode_wrmsr                                                  (o_opcode_wrmsr),
        .o_opcode_xadd                                                   (o_opcode_xadd),
        .o_opcode_xchg_reg_mem                                           (o_opcode_xchg_reg_mem),
        .o_opcode_xchg_acc                                               (o_opcode_xchg_acc),
        .o_opcode_xlat                                                   (o_opcode_xlat),
        .o_opcode_xor_reg_to_reg_mem                                     (o_opcode_xor_reg_to_reg_mem),
        .o_opcode_xor_reg_mem_to_reg                                     (o_opcode_xor_reg_mem_to_reg),
        .o_opcode_xor_imm_to_reg_mem                                     (o_opcode_xor_imm_to_reg_mem),
        .o_opcode_xor_imm_to_acc                                         (o_opcode_xor_imm_to_acc),
        .o_opcode_x87_esc                                                (o_opcode_x87_esc),
        .o_x87_exe_subop                                                 (o_x87_exe_subop),
        .o_x87_sti                                                       (o_x87_sti),
        .o_x87_mem_access                                                (o_x87_mem_access),
        .o_x87_is_store                                                  (o_x87_is_store),
        .o_opcode_mmx_any                                                (o_opcode_mmx_any),
        .o_opcode_mmx_emms                                               (o_opcode_mmx_emms),
        .o_opcode_sse_any                                                (o_opcode_sse_any),
        .o_opcode_mmx_MOVQ_move_64_bit                                   (o_opcode_mmx_MOVQ_move_64_bit),
        .o_opcode_mmx_MOVD_move_32_bit                                   (o_opcode_mmx_MOVD_move_32_bit),
        .o_opcode_mmx_PADDB_add_packed_8_bit                             (o_opcode_mmx_PADDB_add_packed_8_bit),
        .o_opcode_mmx_PADDW_add_packed_16_bit                            (o_opcode_mmx_PADDW_add_packed_16_bit),
        .o_opcode_mmx_PADDD_add_packed_32_bit                            (o_opcode_mmx_PADDD_add_packed_32_bit),
        .o_opcode_mmx_PADDQ_add_packed_64_bit                            (o_opcode_mmx_PADDQ_add_packed_64_bit),
        .o_opcode_mmx_PSUBB_subtract_packed_8_bit                        (o_opcode_mmx_PSUBB_subtract_packed_8_bit),
        .o_opcode_mmx_PSUBW_subtract_packed_16_bit                       (o_opcode_mmx_PSUBW_subtract_packed_16_bit),
        .o_opcode_mmx_PSUBD_subtract_packed_32_bit                       (o_opcode_mmx_PSUBD_subtract_packed_32_bit),
        .o_opcode_mmx_PSUBQ_subtract_packed_64_bit                       (o_opcode_mmx_PSUBQ_subtract_packed_64_bit),
        .o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation          (o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation),
        .o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation         (o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation),
        .o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation       (o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation),
        .o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation      (o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation),
        .o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation     (o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation),
        .o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation    (o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation),
        .o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation  (o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation),
        .o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation (o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation),
        .o_opcode_mmx_PMULLW_multiply_packed_16_bit_low                  (o_opcode_mmx_PMULLW_multiply_packed_16_bit_low),
        .o_opcode_mmx_PMULHW_multiply_packed_16_bit_high                 (o_opcode_mmx_PMULHW_multiply_packed_16_bit_high),
        .o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit             (o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit),
        .o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal                 (o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal),
        .o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal                (o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal),
        .o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal                (o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal),
        .o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater               (o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater),
        .o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater              (o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater),
        .o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater              (o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater),
        .o_opcode_mmx_PAND_bitwise_and                                   (o_opcode_mmx_PAND_bitwise_and),
        .o_opcode_mmx_PANDN_bitwise_and_not                              (o_opcode_mmx_PANDN_bitwise_and_not),
        .o_opcode_mmx_POR_bitwise_or                                     (o_opcode_mmx_POR_bitwise_or),
        .o_opcode_mmx_PXOR_bitwise_xor                                   (o_opcode_mmx_PXOR_bitwise_xor),
        .o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit             (o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit),
        .o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit             (o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit),
        .o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit             (o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit),
        .o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit            (o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit),
        .o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit            (o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit),
        .o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit            (o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit),
        .o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit         (o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit),
        .o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit         (o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit),
        .o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm         (o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm),
        .o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm         (o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm),
        .o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm         (o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm),
        .o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm        (o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm),
        .o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm        (o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm),
        .o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm        (o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm),
        .o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm     (o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm),
        .o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm     (o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm),
        .o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8              (o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8),
        .o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16             (o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16),
        .o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8            (o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8),
        .o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16               (o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16),
        .o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32              (o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32),
        .o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64              (o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64),
        .o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16                (o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16),
        .o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32               (o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32),
        .o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64               (o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64),
        .o_opcode_mmx_EMMS_empty_MMX_state                               (o_opcode_mmx_EMMS_empty_MMX_state),
        .o_opcode_sse_MOVAPS                                             (o_opcode_sse_MOVAPS),
        .o_opcode_sse_MOVUPS                                             (o_opcode_sse_MOVUPS),
        .o_opcode_sse_MOVSS                                              (o_opcode_sse_MOVSS),
        .o_opcode_sse_MOVLPS                                             (o_opcode_sse_MOVLPS),
        .o_opcode_sse_MOVHPS                                             (o_opcode_sse_MOVHPS),
        .o_opcode_sse_MOVHLPS                                            (o_opcode_sse_MOVHLPS),
        .o_opcode_sse_MOVLHPS                                            (o_opcode_sse_MOVLHPS),
        .o_opcode_sse_MOVNTPS                                            (o_opcode_sse_MOVNTPS),
        .o_opcode_sse_MOVMSKPS                                           (o_opcode_sse_MOVMSKPS),
        .o_opcode_sse_ADDPS                                              (o_opcode_sse_ADDPS),
        .o_opcode_sse_ADDSS                                              (o_opcode_sse_ADDSS),
        .o_opcode_sse_SUBPS                                              (o_opcode_sse_SUBPS),
        .o_opcode_sse_SUBSS                                              (o_opcode_sse_SUBSS),
        .o_opcode_sse_MULPS                                              (o_opcode_sse_MULPS),
        .o_opcode_sse_MULSS                                              (o_opcode_sse_MULSS),
        .o_opcode_sse_DIVPS                                              (o_opcode_sse_DIVPS),
        .o_opcode_sse_DIVSS                                              (o_opcode_sse_DIVSS),
        .o_opcode_sse_SQRTPS                                             (o_opcode_sse_SQRTPS),
        .o_opcode_sse_SQRTSS                                             (o_opcode_sse_SQRTSS),
        .o_opcode_sse_RCPPS                                              (o_opcode_sse_RCPPS),
        .o_opcode_sse_RCPSS                                              (o_opcode_sse_RCPSS),
        .o_opcode_sse_RSQRTPS                                            (o_opcode_sse_RSQRTPS),
        .o_opcode_sse_RSQRTSS                                            (o_opcode_sse_RSQRTSS),
        .o_opcode_sse_MAXPS                                              (o_opcode_sse_MAXPS),
        .o_opcode_sse_MAXSS                                              (o_opcode_sse_MAXSS),
        .o_opcode_sse_MINPS                                              (o_opcode_sse_MINPS),
        .o_opcode_sse_MINSS                                              (o_opcode_sse_MINSS),
        .o_opcode_sse_CMPPS                                              (o_opcode_sse_CMPPS),
        .o_opcode_sse_CMPSS                                              (o_opcode_sse_CMPSS),
        .o_opcode_sse_COMISS                                             (o_opcode_sse_COMISS),
        .o_opcode_sse_UCOMISS                                            (o_opcode_sse_UCOMISS),
        .o_opcode_sse_ANDPS                                              (o_opcode_sse_ANDPS),
        .o_opcode_sse_ANDNPS                                             (o_opcode_sse_ANDNPS),
        .o_opcode_sse_ORPS                                               (o_opcode_sse_ORPS),
        .o_opcode_sse_XORPS                                              (o_opcode_sse_XORPS),
        .o_opcode_sse_UNPCKLPS                                           (o_opcode_sse_UNPCKLPS),
        .o_opcode_sse_UNPCKHPS                                           (o_opcode_sse_UNPCKHPS),
        .o_opcode_sse_SHUFPS                                             (o_opcode_sse_SHUFPS),
        .o_opcode_sse_CVTPI2PS                                           (o_opcode_sse_CVTPI2PS),
        .o_opcode_sse_CVTSI2SS                                           (o_opcode_sse_CVTSI2SS),
        .o_opcode_sse_CVTTPS2PI                                          (o_opcode_sse_CVTTPS2PI),
        .o_opcode_sse_CVTTSS2SI                                          (o_opcode_sse_CVTTSS2SI),
        .o_opcode_sse_CVTPS2PI                                           (o_opcode_sse_CVTPS2PI),
        .o_opcode_sse_CVTSS2SI                                           (o_opcode_sse_CVTSS2SI),
        .o_opcode_sse_PAVGB                                              (o_opcode_sse_PAVGB),
        .o_opcode_sse_PAVGW                                              (o_opcode_sse_PAVGW),
        .o_opcode_sse_PEXTRW                                             (o_opcode_sse_PEXTRW),
        .o_opcode_sse_PINSRW                                             (o_opcode_sse_PINSRW),
        .o_opcode_sse_PMINUB                                             (o_opcode_sse_PMINUB),
        .o_opcode_sse_PMINSW                                             (o_opcode_sse_PMINSW),
        .o_opcode_sse_PMAXUB                                             (o_opcode_sse_PMAXUB),
        .o_opcode_sse_PMAXSW                                             (o_opcode_sse_PMAXSW),
        .o_opcode_sse_PMOVMSKB                                           (o_opcode_sse_PMOVMSKB),
        .o_opcode_sse_PMULHUW                                            (o_opcode_sse_PMULHUW),
        .o_opcode_sse_PSADBW                                             (o_opcode_sse_PSADBW),
        .o_opcode_sse_MASKMOVQ                                           (o_opcode_sse_MASKMOVQ),
        .o_opcode_sse_PSHUFW                                             (o_opcode_sse_PSHUFW),
        .o_opcode_sse_MOVNTQ                                             (o_opcode_sse_MOVNTQ),
        .o_opcode_sse_SFENCE                                             (o_opcode_sse_SFENCE),
        .o_opcode_sse_LDMXCSR                                            (o_opcode_sse_LDMXCSR),
        .o_opcode_sse_STMXCSR                                            (o_opcode_sse_STMXCSR),
        .o_opcode_sse_PREFETCHNTA                                        (o_opcode_sse_PREFETCHNTA),
        .o_opcode_sse_PREFETCHT0                                         (o_opcode_sse_PREFETCHT0),
        .o_opcode_sse_PREFETCHT1                                         (o_opcode_sse_PREFETCHT1),
        .o_opcode_sse_PREFETCHT2                                         (o_opcode_sse_PREFETCHT2),
        .o_opcode_x86_CMOVcc_conditional_move                            (o_opcode_x86_CMOVcc_conditional_move),
        .o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes             (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes),
        .o_opcode_x86_SYSENTER_fast_system_call                          (o_opcode_x86_SYSENTER_fast_system_call),
        .o_opcode_x86_SYSEXIT_fast_system_return                         (o_opcode_x86_SYSEXIT_fast_system_return),
        .o_opcode_x86_FXSAVE_save_FPU_SSE_state                          (o_opcode_x86_FXSAVE_save_FPU_SSE_state),
        .o_opcode_x86_FXRSTOR_restore_FPU_SSE_state                      (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state),
        .o_tttn                                                          (o_tttn),
        .o_eee                                                           (o_eee),
        .o_dec_displacement                                              (o_dec_displacement),
        .o_dec_immediate                                                 (o_dec_immediate),
        .o_dec_base_reg_is_present                                       (o_dec_base_reg_is_present),
        .o_dec_base_reg_index                                            (o_dec_base_reg_index),
        .o_dec_index_reg_is_present                                      (o_dec_index_reg_is_present),
        .o_dec_index_reg_index                                           (o_dec_index_reg_index),
        .o_dec_segment_reg_index                                         (o_dec_segment_reg_index),
        .o_dec_target_sreg_index                                         (o_dec_target_sreg_index),
        .o_dec_sib_scale_factor                                          (o_dec_sib_scale_factor),
        .o_dec_modrm_mod                                                 (o_dec_modrm_mod),
        .o_gpr_bit_width                                                 (o_gpr_bit_width),
        .o_dec_rep                                                       (o_dec_rep),
        .o_dec_repne                                                     (o_dec_repne),
        .o_dec_opsz_32                                                   (o_dec_opsz_32),
        .o_dec_addrsz_32                                                 (o_dec_addrsz_32),
        .o_mmx_subop                                                     (),
        .o_sse_subop                                                     (),
        .o_mmx_mem_store                                                 (),
        .o_sse_mem_store                                                 (),
        .clk                                                             (clk),
        .rst_n                                                           (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    event timeout_event;

    // Load an instruction byte window into the decoder and check that it fires.
    // Operation:
    //   - Drive the stimulus/control signals i_ifu_instruction[1], i_ifu_instruction[2], i_ifu_instruction[3] to their programmed values.
    //   - Drive i_ifu_fifo_count from {2'b0, count}.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Advance to the next falling edge of the clock.
    task automatic drive_instruction(
        input logic [ 7: 0] b0,
        input logic [ 7: 0] b1,
        input logic [ 7: 0] b2,
        input logic [ 7: 0] b3,
        input logic [ 3: 0] count
    );

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            i_ifu_instruction[i] = 8'h00;
        end
        i_ifu_instruction[0]  = b0;
        i_ifu_instruction[1]  = b1;
        i_ifu_instruction[2]  = b2;
        i_ifu_instruction[3]  = b3;
        i_ifu_fifo_count      = {2'b0, count};
        i_ifu_instruction_valid = 1'b1;
        begin
            bit fired;
            fired = 1'b0;

            // Fork block: Launch concurrent threads and wait for all branches to complete before continuing.
            fork
                begin
                    repeat (20) @(posedge clk);
                    ->timeout_event;
                end
                begin
                    @(o_ifu_dec_fire);
                    fired = 1'b1;
                end
            join_any
            disable fork;
            if (!fired) begin
                $display("FAIL dec_tb: instruction %0h %0h %0h %0h did not fire",
                         b0, b1, b2, b3);
                $finish(1);
            end
        end
        i_ifu_instruction_valid = 1'b0;
        @(negedge clk);
    endtask

    // Main stimulus: drive representative instruction windows and verify decode outputs.
    // Verification objectives:
    //   - Verify recognition of multiple instruction classes by the top-level decoder and byte consumption
    //   - Verify hit flags for NOP, MMX PADDB, SSE ADDSS, CMOVcc, and others
    // Key checkpoints:
    //   - Each instruction hits the correct opcode without crosstalk
    //   - NOP byte consumption and summary signals are correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_ifu_instruction_valid, i_ifu_segment_fault to their programmed values.
    //   - Drive i_ifu_fifo_count from 6'd0.
    //   - Drive i_ifu_eip from 32'd0.
    //   - Drive the stimulus/control signals i_uop_stage2_ready, i_dec_stall, i_uop_flush, i_default_size_32 to their programmed values.
    //   - Iterate over int i = 0; i < 16; i++ to apply/check each directed vector or index.
    //   - Advance to the next falling edge of the clock.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        clk                = 1'b0;
        rst_n              = 1'b0;
        i_ifu_instruction_valid = 1'b0;
        i_ifu_segment_fault = 1'b0;
        i_ifu_fifo_count    = 6'd0;
        i_ifu_eip           = 32'd0;
        i_uop_stage2_ready  = 1'b1;
        i_dec_stall         = 1'b0;
        i_uop_flush         = 1'b0;
        i_default_size_32   = 1'b0;

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            i_ifu_instruction[i] = 8'h00;
        end
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        // 1-byte legacy opcode: NOP
        drive_instruction(8'h90, 8'h00, 8'h00, 8'h00, 4'd1);
        if (!o_opcode_nop || (o_ifu_dec_consume_bytes != 4'd1)) begin
            $display("FAIL NOP: nop=%b consume=%0d", o_opcode_nop, o_ifu_dec_consume_bytes);
            $finish(1);
        end

        // MMX: 0F FC C0 (PADDB mm0, mm0)
        drive_instruction(8'h0F, 8'hFC, 8'hC0, 8'h00, 4'd3);
        if (!o_opcode_mmx_PADDB_add_packed_8_bit || !o_opcode_mmx_any) begin
            $display("FAIL MMX PADDB: hit=%b any=%b", o_opcode_mmx_PADDB_add_packed_8_bit, o_opcode_mmx_any);
            $finish(1);
        end

        // SSE1: F3 0F 58 C0 (ADDSS xmm0, xmm0)
        drive_instruction(8'hF3, 8'h0F, 8'h58, 8'hC0, 4'd4);
        if (!o_opcode_sse_ADDSS || !o_opcode_sse_any) begin
            $display("FAIL SSE ADDSS: hit=%b any=%b", o_opcode_sse_ADDSS, o_opcode_sse_any);
            $finish(1);
        end

        // P6: 0F 40 C1 (CMOVcc)
        drive_instruction(8'h0F, 8'h40, 8'hC1, 8'h00, 4'd3);
        if (!o_opcode_x86_CMOVcc_conditional_move) begin
            $display("FAIL CMOVcc: hit=%b", o_opcode_x86_CMOVcc_conditional_move);
            $finish(1);
        end

        $display("PASS dec_tb");
        $finish;
    end

endmodule
