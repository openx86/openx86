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
//  File       : uop_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 15:59:14 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify decode, conversion and queuing integration.
// ----------------------------------------------------------------------------
//  Description:
//  Checks NOP and MOV immediate, backpressure, EIP and flush.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module uop_tb;
    logic                    clk;
    logic                    rst_n;
    logic [15: 0][7: 0]      instruction;
    logic                    instruction_valid;
    logic [5: 0]             count;
    logic [31: 0]            eip;
    logic [3: 0]             consume;
    logic                    dec_error;
    logic                    flush;
    logic                    valid;
    logic                    reg_ready;
    logic                    stall;
    micro_op_t               uop_data;

    logic [ 2: 0]      w_dec_base_reg_index;
    logic              w_dec_base_reg_is_present;
    logic [31: 0]      w_dec_displacement;
    logic [31: 0]      w_dec_immediate;
    logic [ 2: 0]      w_dec_index_reg_index;
    logic              w_dec_index_reg_is_present;
    logic [ 1: 0]      w_dec_modrm_mod;
    logic [ 2: 0]      w_dec_segment_reg_index;
    logic [ 2: 0]      w_dec_target_sreg_index;
    logic [ 1: 0]      w_dec_sib_scale_factor;
    logic [ 2: 0]      w_gpr_bit_width;
    logic              w_dec_rep;
    logic              w_dec_repne;
    logic              w_dec_lock;
    logic              w_dec_opsz_32;
    logic              w_dec_addrsz_32;
    logic [ 2: 0]      w_eee;
    logic              w_opcode_aaa;
    logic              w_opcode_aad;
    logic              w_opcode_aam;
    logic              w_opcode_aas;
    logic              w_opcode_adc_imm_to_acc;
    logic              w_opcode_adc_imm_to_reg_mem;
    logic              w_opcode_adc_reg_mem_to_reg;
    logic              w_opcode_adc_reg_to_reg_mem;
    logic              w_opcode_add_imm_to_acc;
    logic              w_opcode_add_imm_to_reg_mem;
    logic              w_opcode_add_reg_mem_to_reg;
    logic              w_opcode_add_reg_to_reg_mem;
    logic              w_opcode_and_imm_to_acc;
    logic              w_opcode_and_imm_to_reg_mem;
    logic              w_opcode_and_reg_mem_to_reg;
    logic              w_opcode_and_reg_to_reg_mem;
    logic              w_opcode_arpl;
    logic              w_opcode_bound;
    logic              w_opcode_bsf;
    logic              w_opcode_bsr;
    logic              w_opcode_bswap;
    logic              w_opcode_bt_imm;
    logic              w_opcode_bt_reg;
    logic              w_opcode_btc_imm;
    logic              w_opcode_btc_reg;
    logic              w_opcode_btr_imm;
    logic              w_opcode_btr_reg;
    logic              w_opcode_bts_imm;
    logic              w_opcode_bts_reg;
    logic              w_opcode_call_far_direct;
    logic              w_opcode_call_far_indirect;
    logic              w_opcode_call_near_direct;
    logic              w_opcode_call_near_indirect;
    logic              w_opcode_cbw;
    logic              w_opcode_cdq;
    logic              w_opcode_clc;
    logic              w_opcode_cld;
    logic              w_opcode_cli;
    logic              w_opcode_clts;
    logic              w_opcode_cmc;
    logic              w_opcode_cmp_imm_acc;
    logic              w_opcode_cmp_imm_reg_mem;
    logic              w_opcode_cmp_mem_reg;
    logic              w_opcode_cmp_reg_mem;
    logic              w_opcode_cmps;
    logic              w_opcode_cmpxchg;
    logic              w_opcode_cpuid;
    logic              w_opcode_cwd;
    logic              w_opcode_cwde;
    logic              w_opcode_daa;
    logic              w_opcode_das;
    logic              w_opcode_dec_reg;
    logic              w_opcode_dec_reg_mem;
    logic              w_opcode_div;
    logic              w_opcode_hlt;
    logic              w_opcode_idiv;
    logic              w_opcode_imul_acc;
    logic              w_opcode_imul_imm;
    logic              w_opcode_imul_reg;
    logic              w_opcode_in_fixed;
    logic              w_opcode_in_var;
    logic              w_opcode_inc_reg;
    logic              w_opcode_inc_reg_mem;
    logic              w_opcode_ins;
    logic              w_opcode_str_w;
    logic              w_opcode_int_3;
    logic              w_opcode_int_4;
    logic              w_opcode_int_n;
    logic              w_opcode_invd;
    logic              w_opcode_invlpg;
    logic              w_opcode_invpcid;
    logic              w_opcode_iret;
    logic              w_opcode_jcc_near;
    logic              w_opcode_jcc_short;
    logic              w_opcode_jcxz;
    logic              w_opcode_jmp_far_direct;
    logic              w_opcode_jmp_far_indirect;
    logic              w_opcode_jmp_near_direct;
    logic              w_opcode_jmp_near_indirect;
    logic              w_opcode_jmp_short;
    logic              w_opcode_lahf;
    logic              w_opcode_lar;
    logic              w_opcode_lds;
    logic              w_opcode_lea;
    logic              w_opcode_enter;
    logic              w_opcode_leave;
    logic              w_opcode_les;
    logic              w_opcode_lfs;
    logic              w_opcode_lgdt;
    logic              w_opcode_lgs;
    logic              w_opcode_lidt;
    logic              w_opcode_lldt;
    logic              w_opcode_lmsw;
    logic              w_opcode_lods;
    logic              w_opcode_loop;
    logic              w_opcode_loopnz;
    logic              w_opcode_loopz;
    logic              w_opcode_lsl;
    logic              w_opcode_lss;
    logic              w_opcode_ltr;
    logic              w_opcode_mov_acc_to_mem;
    logic              w_opcode_mov_cr_from_reg;
    logic              w_opcode_mov_dr_from_reg;
    logic              w_opcode_mov_imm_to_reg;
    logic              w_opcode_mov_imm_to_reg_mem;
    logic              w_opcode_mov_mem_to_acc;
    logic              w_opcode_mov_reg_from_cr;
    logic              w_opcode_mov_reg_from_dr;
    logic              w_opcode_mov_reg_from_tr;
    logic              w_opcode_mov_reg_mem_to_reg;
    logic              w_opcode_mov_reg_mem_to_sreg;
    logic              w_opcode_mov_reg_to_reg_mem;
    logic              w_opcode_mov_sreg_to_reg_mem;
    logic              w_opcode_mov_tr_from_reg;
    logic              w_opcode_movbe_mem_reg;
    logic              w_opcode_movbe_reg_mem;
    logic              w_opcode_movs;
    logic              w_opcode_movsx;
    logic              w_opcode_movzx;
    logic              w_opcode_mul;
    logic              w_opcode_neg;
    logic              w_opcode_nop;
    logic              w_opcode_nop_multibyte;
    logic              w_opcode_not;
    logic              w_opcode_or_imm_to_acc;
    logic              w_opcode_or_imm_to_reg_mem;
    logic              w_opcode_or_reg_mem_to_reg;
    logic              w_opcode_or_reg_to_reg_mem;
    logic              w_opcode_out_fixed;
    logic              w_opcode_out_var;
    logic              w_opcode_outs;
    logic              w_opcode_pop_reg;
    logic              w_opcode_pop_reg_mem;
    logic              w_opcode_pop_sreg_2;
    logic              w_opcode_pop_sreg_3;
    logic              w_opcode_popa;
    logic              w_opcode_popf;
    logic              w_opcode_push_imm;
    logic              w_opcode_push_reg;
    logic              w_opcode_push_reg_mem;
    logic              w_opcode_push_sreg_2;
    logic              w_opcode_push_sreg_3;
    logic              w_opcode_pusha;
    logic              w_opcode_pushf;
    logic              w_opcode_rcl_1;
    logic              w_opcode_rcl_cl;
    logic              w_opcode_rcl_imm;
    logic              w_opcode_rcr_1;
    logic              w_opcode_rcr_cl;
    logic              w_opcode_rcr_imm;
    logic              w_opcode_rdmsr;
    logic              w_opcode_rdpmc;
    logic              w_opcode_rdtsc;
    logic              w_opcode_rdtscp;
    logic              w_opcode_ret_far;
    logic              w_opcode_ret_far_imm;
    logic              w_opcode_ret_near;
    logic              w_opcode_ret_near_imm;
    logic              w_opcode_rol_1;
    logic              w_opcode_rol_cl;
    logic              w_opcode_rol_imm;
    logic              w_opcode_ror_1;
    logic              w_opcode_ror_cl;
    logic              w_opcode_ror_imm;
    logic              w_opcode_rsm;
    logic              w_opcode_sahf;
    logic              w_opcode_sar_1;
    logic              w_opcode_sar_cl;
    logic              w_opcode_sar_imm;
    logic              w_opcode_sbb_imm_to_acc;
    logic              w_opcode_sbb_imm_to_reg_mem;
    logic              w_opcode_sbb_reg_mem_to_reg;
    logic              w_opcode_sbb_reg_to_reg_mem;
    logic              w_opcode_scas;
    logic              w_opcode_setcc;
    logic              w_opcode_sgdt;
    logic              w_opcode_shl_1;
    logic              w_opcode_shl_cl;
    logic              w_opcode_shl_imm;
    logic              w_opcode_shld_cl;
    logic              w_opcode_shld_imm;
    logic              w_opcode_shr_1;
    logic              w_opcode_shr_cl;
    logic              w_opcode_shr_imm;
    logic              w_opcode_shrd_cl;
    logic              w_opcode_shrd_imm;
    logic              w_opcode_sidt;
    logic              w_opcode_sldt;
    logic              w_opcode_smsw;
    logic              w_opcode_stc;
    logic              w_opcode_std;
    logic              w_opcode_sti;
    logic              w_opcode_stos;
    logic              w_opcode_str;
    logic              w_opcode_sub_imm_to_acc;
    logic              w_opcode_sub_imm_to_reg_mem;
    logic              w_opcode_sub_reg_mem_to_reg;
    logic              w_opcode_sub_reg_to_reg_mem;
    logic              w_opcode_test_imm_acc;
    logic              w_opcode_test_imm_reg_mem;
    logic              w_opcode_test_reg_mem;
    logic              w_opcode_ud0;
    logic              w_opcode_ud1;
    logic              w_opcode_ud2;
    logic              w_opcode_verr;
    logic              w_opcode_verw;
    logic              w_opcode_wait;
    logic              w_opcode_wbinvd;
    logic              w_opcode_wrmsr;
    logic              w_opcode_x87_esc;
    logic [ 5: 0]      w_x87_exe_subop;
    logic [ 2: 0]      w_x87_sti;
    logic              w_x87_mem_access;
    logic              w_x87_is_store;
    logic              w_x87_mem64;
    logic [10: 0]      w_x87_opcode;
    logic [ 1: 0]      w_x87_int_mem;
    logic              w_opcode_mmx_any;
    logic              w_opcode_mmx_emms;
    logic [ 5: 0]      w_mmx_subop;
    logic              w_mmx_mem_store;
    logic              w_opcode_x86_CMOVcc;
    logic              w_opcode_x86_CMPXCHG8B;
    logic              w_opcode_x86_SYSENTER;
    logic              w_opcode_x86_SYSEXIT;
    logic              w_opcode_x86_FXSAVE;
    logic              w_opcode_x86_FXRSTOR;
    logic              w_opcode_xadd;
    logic              w_opcode_xchg_acc;
    logic              w_opcode_xchg_reg_mem;
    logic              w_opcode_xlat;
    logic              w_opcode_xor_imm_to_acc;
    logic              w_opcode_xor_imm_to_reg_mem;
    logic              w_opcode_xor_reg_mem_to_reg;
    logic              w_opcode_xor_reg_to_reg_mem;
    logic [ 3: 0]      w_tttn;

    logic       uop_stage2_valid;
    logic uop_stage2_ready;
    logic ifu_dec_ready_raw;
    logic ifu_dec_fire_raw;

    // Fire is the decode consumption event. FSM advance, IFU EIP advance, IFU instruction pop, and queue push
    // must all observe the same event; previously only fire was gated by ~i_stall while the FSM used the raw condition,
    // so when fire collided with a stall cycle, IFU did not consume and the decoder decoded the same instruction twice (the true cause of
    // the progA add double-execution, silently masked by sticky in the static-fingerprint era). Stall is now applied consistently
    // to the FSM (can_fire_to_uop & ~i_dec_stall), keeping all four parties in agreement on the same cycle; during stalls
    // decode stays in READY, and backpressure is shared by o_stage2_ready (queue full) and i_stall
    // together.
    wire logic                    dec_ready = ifu_dec_ready_raw;
    wire logic                    dec_fire = ifu_dec_fire_raw;

    dec u_dec (
        .i_ifu_instruction            (instruction),
        .i_ifu_instruction_valid      (instruction_valid),
        .i_ifu_segment_fault          (1'b0),
        .i_ifu_fifo_count             (count),
        .i_ifu_eip                    (eip),
        .i_dec_stall                  (stall),
        .o_ifu_dec_ready              (ifu_dec_ready_raw),
        .o_ifu_dec_fire               (ifu_dec_fire_raw),
        .o_ifu_dec_consume_bytes      (consume),
        .o_ifu_dec_error              (dec_error),
        .o_uop_stage2_valid           (uop_stage2_valid),
        .i_uop_stage2_ready           (uop_stage2_ready),
        .i_uop_flush                  (flush),
        .i_default_size_32            (1'b0),
        .o_dec_base_reg_index         (w_dec_base_reg_index),
        .o_dec_base_reg_is_present    (w_dec_base_reg_is_present),
        .o_dec_displacement           (w_dec_displacement),
        .o_dec_immediate              (w_dec_immediate),
        .o_dec_index_reg_index        (w_dec_index_reg_index),
        .o_dec_index_reg_is_present   (w_dec_index_reg_is_present),
        .o_dec_modrm_mod              (w_dec_modrm_mod),
        .o_dec_segment_reg_index      (w_dec_segment_reg_index),
        .o_dec_target_sreg_index      (w_dec_target_sreg_index),
        .o_dec_sib_scale_factor       (w_dec_sib_scale_factor),
        .o_gpr_bit_width              (w_gpr_bit_width),
        .o_dec_rep                    (w_dec_rep),
        .o_dec_repne                  (w_dec_repne),
        .o_dec_lock                   (w_dec_lock),
        .o_dec_opsz_32                (w_dec_opsz_32),
        .o_dec_addrsz_32              (w_dec_addrsz_32),
        .o_eee                        (w_eee),
        .o_mopcode_aaa                 (w_opcode_aaa),
        .o_mopcode_aad                 (w_opcode_aad),
        .o_mopcode_aam                 (w_opcode_aam),
        .o_mopcode_aas                 (w_opcode_aas),
        .o_mopcode_adc_imm_to_acc      (w_opcode_adc_imm_to_acc),
        .o_mopcode_adc_imm_to_reg_mem  (w_opcode_adc_imm_to_reg_mem),
        .o_mopcode_adc_reg_mem_to_reg  (w_opcode_adc_reg_mem_to_reg),
        .o_mopcode_adc_reg_to_reg_mem  (w_opcode_adc_reg_to_reg_mem),
        .o_mopcode_add_imm_to_acc      (w_opcode_add_imm_to_acc),
        .o_mopcode_add_imm_to_reg_mem  (w_opcode_add_imm_to_reg_mem),
        .o_mopcode_add_reg_mem_to_reg  (w_opcode_add_reg_mem_to_reg),
        .o_mopcode_add_reg_to_reg_mem  (w_opcode_add_reg_to_reg_mem),
        .o_mopcode_and_imm_to_acc      (w_opcode_and_imm_to_acc),
        .o_mopcode_and_imm_to_reg_mem  (w_opcode_and_imm_to_reg_mem),
        .o_mopcode_and_reg_mem_to_reg  (w_opcode_and_reg_mem_to_reg),
        .o_mopcode_and_reg_to_reg_mem  (w_opcode_and_reg_to_reg_mem),
        .o_mopcode_arpl                (w_opcode_arpl),
        .o_mopcode_bound               (w_opcode_bound),
        .o_mopcode_bsf                 (w_opcode_bsf),
        .o_mopcode_bsr                 (w_opcode_bsr),
        .o_mopcode_bswap               (w_opcode_bswap),
        .o_mopcode_bt_imm              (w_opcode_bt_imm),
        .o_mopcode_bt_reg              (w_opcode_bt_reg),
        .o_mopcode_btc_imm             (w_opcode_btc_imm),
        .o_mopcode_btc_reg             (w_opcode_btc_reg),
        .o_mopcode_btr_imm             (w_opcode_btr_imm),
        .o_mopcode_btr_reg             (w_opcode_btr_reg),
        .o_mopcode_bts_imm             (w_opcode_bts_imm),
        .o_mopcode_bts_reg             (w_opcode_bts_reg),
        .o_mopcode_call_far_direct     (w_opcode_call_far_direct),
        .o_mopcode_call_far_indirect   (w_opcode_call_far_indirect),
        .o_mopcode_call_near_direct    (w_opcode_call_near_direct),
        .o_mopcode_call_near_indirect  (w_opcode_call_near_indirect),
        .o_mopcode_cbw                 (w_opcode_cbw),
        .o_mopcode_cdq                 (w_opcode_cdq),
        .o_mopcode_clc                 (w_opcode_clc),
        .o_mopcode_cld                 (w_opcode_cld),
        .o_mopcode_cli                 (w_opcode_cli),
        .o_mopcode_clts                (w_opcode_clts),
        .o_mopcode_cmc                 (w_opcode_cmc),
        .o_mopcode_cmp_imm_acc         (w_opcode_cmp_imm_acc),
        .o_mopcode_cmp_imm_reg_mem     (w_opcode_cmp_imm_reg_mem),
        .o_mopcode_cmp_mem_reg         (w_opcode_cmp_mem_reg),
        .o_mopcode_cmp_reg_mem         (w_opcode_cmp_reg_mem),
        .o_mopcode_cmps                (w_opcode_cmps),
        .o_mopcode_cmpxchg             (w_opcode_cmpxchg),
        .o_mopcode_cpuid               (w_opcode_cpuid),
        .o_mopcode_cwd                 (w_opcode_cwd),
        .o_mopcode_cwde                (w_opcode_cwde),
        .o_mopcode_daa                 (w_opcode_daa),
        .o_mopcode_das                 (w_opcode_das),
        .o_mopcode_dec_reg             (w_opcode_dec_reg),
        .o_mopcode_dec_reg_mem         (w_opcode_dec_reg_mem),
        .o_mopcode_div                 (w_opcode_div),
        .o_mopcode_hlt                 (w_opcode_hlt),
        .o_mopcode_idiv                (w_opcode_idiv),
        .o_mopcode_imul_acc            (w_opcode_imul_acc),
        .o_mopcode_imul_imm            (w_opcode_imul_imm),
        .o_mopcode_imul_reg            (w_opcode_imul_reg),
        .o_mopcode_in_fixed            (w_opcode_in_fixed),
        .o_mopcode_in_var              (w_opcode_in_var),
        .o_mopcode_inc_reg             (w_opcode_inc_reg),
        .o_mopcode_inc_reg_mem         (w_opcode_inc_reg_mem),
        .o_mopcode_ins                 (w_opcode_ins),
.o_mopcode_str_w                       (w_opcode_str_w),
        .o_mopcode_int_3               (w_opcode_int_3),
        .o_mopcode_int_4               (w_opcode_int_4),
        .o_mopcode_int_n               (w_opcode_int_n),
        .o_mopcode_invd                (w_opcode_invd),
        .o_mopcode_invlpg              (w_opcode_invlpg),
        .o_mopcode_invpcid             (w_opcode_invpcid),
        .o_mopcode_iret                (w_opcode_iret),
        .o_mopcode_jcc_near            (w_opcode_jcc_near),
        .o_mopcode_jcc_short           (w_opcode_jcc_short),
        .o_mopcode_jcxz                (w_opcode_jcxz),
        .o_mopcode_jmp_far_direct      (w_opcode_jmp_far_direct),
        .o_mopcode_jmp_far_indirect    (w_opcode_jmp_far_indirect),
        .o_mopcode_jmp_near_direct     (w_opcode_jmp_near_direct),
        .o_mopcode_jmp_near_indirect   (w_opcode_jmp_near_indirect),
        .o_mopcode_jmp_short           (w_opcode_jmp_short),
        .o_mopcode_lahf                (w_opcode_lahf),
        .o_mopcode_lar                 (w_opcode_lar),
        .o_mopcode_lds                 (w_opcode_lds),
        .o_mopcode_lea                 (w_opcode_lea),
        .o_mopcode_enter               (w_opcode_enter),
        .o_mopcode_leave               (w_opcode_leave),
        .o_mopcode_les                 (w_opcode_les),
        .o_mopcode_lfs                 (w_opcode_lfs),
        .o_mopcode_lgdt                (w_opcode_lgdt),
        .o_mopcode_lgs                 (w_opcode_lgs),
        .o_mopcode_lidt                (w_opcode_lidt),
        .o_mopcode_lldt                (w_opcode_lldt),
        .o_mopcode_lmsw                (w_opcode_lmsw),
        .o_mopcode_lods                (w_opcode_lods),
        .o_mopcode_loop                (w_opcode_loop),
        .o_mopcode_loopnz              (w_opcode_loopnz),
        .o_mopcode_loopz               (w_opcode_loopz),
        .o_mopcode_lsl                 (w_opcode_lsl),
        .o_mopcode_lss                 (w_opcode_lss),
        .o_mopcode_ltr                 (w_opcode_ltr),
        .o_mopcode_mov_acc_to_mem      (w_opcode_mov_acc_to_mem),
        .o_mopcode_mov_cr_from_reg     (w_opcode_mov_cr_from_reg),
        .o_mopcode_mov_dr_from_reg     (w_opcode_mov_dr_from_reg),
        .o_mopcode_mov_imm_to_reg      (w_opcode_mov_imm_to_reg),
        .o_mopcode_mov_imm_to_reg_mem  (w_opcode_mov_imm_to_reg_mem),
        .o_mopcode_mov_mem_to_acc      (w_opcode_mov_mem_to_acc),
        .o_mopcode_mov_reg_from_cr     (w_opcode_mov_reg_from_cr),
        .o_mopcode_mov_reg_from_dr     (w_opcode_mov_reg_from_dr),
        .o_mopcode_mov_reg_from_tr     (w_opcode_mov_reg_from_tr),
        .o_mopcode_mov_reg_mem_to_reg  (w_opcode_mov_reg_mem_to_reg),
        .o_mopcode_mov_reg_mem_to_sreg (w_opcode_mov_reg_mem_to_sreg),
        .o_mopcode_mov_reg_to_reg_mem  (w_opcode_mov_reg_to_reg_mem),
        .o_mopcode_mov_sreg_to_reg_mem (w_opcode_mov_sreg_to_reg_mem),
        .o_mopcode_mov_tr_from_reg     (w_opcode_mov_tr_from_reg),
        .o_mopcode_movbe_mem_reg       (w_opcode_movbe_mem_reg),
        .o_mopcode_movbe_reg_mem       (w_opcode_movbe_reg_mem),
        .o_mopcode_movs                (w_opcode_movs),
        .o_mopcode_movsx               (w_opcode_movsx),
        .o_mopcode_movzx               (w_opcode_movzx),
        .o_mopcode_mul                 (w_opcode_mul),
        .o_mopcode_neg                 (w_opcode_neg),
        .o_mopcode_nop                 (w_opcode_nop),
        .o_mopcode_nop_multibyte       (w_opcode_nop_multibyte),
        .o_mopcode_not                 (w_opcode_not),
        .o_mopcode_or_imm_to_acc       (w_opcode_or_imm_to_acc),
        .o_mopcode_or_imm_to_reg_mem   (w_opcode_or_imm_to_reg_mem),
        .o_mopcode_or_reg_mem_to_reg   (w_opcode_or_reg_mem_to_reg),
        .o_mopcode_or_reg_to_reg_mem   (w_opcode_or_reg_to_reg_mem),
        .o_mopcode_out_fixed           (w_opcode_out_fixed),
        .o_mopcode_out_var             (w_opcode_out_var),
        .o_mopcode_outs                (w_opcode_outs),
        .o_mopcode_pop_reg             (w_opcode_pop_reg),
        .o_mopcode_pop_reg_mem         (w_opcode_pop_reg_mem),
        .o_mopcode_pop_sreg_2          (w_opcode_pop_sreg_2),
        .o_mopcode_pop_sreg_3          (w_opcode_pop_sreg_3),
        .o_mopcode_popa                (w_opcode_popa),
        .o_mopcode_popf                (w_opcode_popf),
        .o_mopcode_push_imm            (w_opcode_push_imm),
        .o_mopcode_push_reg            (w_opcode_push_reg),
        .o_mopcode_push_reg_mem        (w_opcode_push_reg_mem),
        .o_mopcode_push_sreg_2         (w_opcode_push_sreg_2),
        .o_mopcode_push_sreg_3         (w_opcode_push_sreg_3),
        .o_mopcode_pusha               (w_opcode_pusha),
        .o_mopcode_pushf               (w_opcode_pushf),
        .o_mopcode_rcl_1               (w_opcode_rcl_1),
        .o_mopcode_rcl_cl              (w_opcode_rcl_cl),
        .o_mopcode_rcl_imm             (w_opcode_rcl_imm),
        .o_mopcode_rcr_1               (w_opcode_rcr_1),
        .o_mopcode_rcr_cl              (w_opcode_rcr_cl),
        .o_mopcode_rcr_imm             (w_opcode_rcr_imm),
        .o_mopcode_rdmsr               (w_opcode_rdmsr),
        .o_mopcode_rdpmc               (w_opcode_rdpmc),
        .o_mopcode_rdtsc               (w_opcode_rdtsc),
        .o_mopcode_rdtscp              (w_opcode_rdtscp),
        .o_mopcode_ret_far             (w_opcode_ret_far),
        .o_mopcode_ret_far_imm         (w_opcode_ret_far_imm),
        .o_mopcode_ret_near            (w_opcode_ret_near),
        .o_mopcode_ret_near_imm        (w_opcode_ret_near_imm),
        .o_mopcode_rol_1               (w_opcode_rol_1),
        .o_mopcode_rol_cl              (w_opcode_rol_cl),
        .o_mopcode_rol_imm             (w_opcode_rol_imm),
        .o_mopcode_ror_1               (w_opcode_ror_1),
        .o_mopcode_ror_cl              (w_opcode_ror_cl),
        .o_mopcode_ror_imm             (w_opcode_ror_imm),
        .o_mopcode_rsm                 (w_opcode_rsm),
        .o_mopcode_sahf                (w_opcode_sahf),
        .o_mopcode_sar_1               (w_opcode_sar_1),
        .o_mopcode_sar_cl              (w_opcode_sar_cl),
        .o_mopcode_sar_imm             (w_opcode_sar_imm),
        .o_mopcode_sbb_imm_to_acc      (w_opcode_sbb_imm_to_acc),
        .o_mopcode_sbb_imm_to_reg_mem  (w_opcode_sbb_imm_to_reg_mem),
        .o_mopcode_sbb_reg_mem_to_reg  (w_opcode_sbb_reg_mem_to_reg),
        .o_mopcode_sbb_reg_to_reg_mem  (w_opcode_sbb_reg_to_reg_mem),
        .o_mopcode_scas                (w_opcode_scas),
        .o_mopcode_setcc               (w_opcode_setcc),
        .o_mopcode_sgdt                (w_opcode_sgdt),
        .o_mopcode_shl_1               (w_opcode_shl_1),
        .o_mopcode_shl_cl              (w_opcode_shl_cl),
        .o_mopcode_shl_imm             (w_opcode_shl_imm),
        .o_mopcode_shld_cl             (w_opcode_shld_cl),
        .o_mopcode_shld_imm            (w_opcode_shld_imm),
        .o_mopcode_shr_1               (w_opcode_shr_1),
        .o_mopcode_shr_cl              (w_opcode_shr_cl),
        .o_mopcode_shr_imm             (w_opcode_shr_imm),
        .o_mopcode_shrd_cl             (w_opcode_shrd_cl),
        .o_mopcode_shrd_imm            (w_opcode_shrd_imm),
        .o_mopcode_sidt                (w_opcode_sidt),
        .o_mopcode_sldt                (w_opcode_sldt),
        .o_mopcode_smsw                (w_opcode_smsw),
        .o_mopcode_stc                 (w_opcode_stc),
        .o_mopcode_std                 (w_opcode_std),
        .o_mopcode_sti                 (w_opcode_sti),
        .o_mopcode_stos                (w_opcode_stos),
        .o_mopcode_str                 (w_opcode_str),
        .o_mopcode_sub_imm_to_acc      (w_opcode_sub_imm_to_acc),
        .o_mopcode_sub_imm_to_reg_mem  (w_opcode_sub_imm_to_reg_mem),
        .o_mopcode_sub_reg_mem_to_reg  (w_opcode_sub_reg_mem_to_reg),
        .o_mopcode_sub_reg_to_reg_mem  (w_opcode_sub_reg_to_reg_mem),
        .o_mopcode_test_imm_acc        (w_opcode_test_imm_acc),
        .o_mopcode_test_imm_reg_mem    (w_opcode_test_imm_reg_mem),
        .o_mopcode_test_reg_mem        (w_opcode_test_reg_mem),
        .o_mopcode_ud0                 (w_opcode_ud0),
        .o_mopcode_ud1                 (w_opcode_ud1),
        .o_mopcode_ud2                 (w_opcode_ud2),
        .o_mopcode_verr                (w_opcode_verr),
        .o_mopcode_verw                (w_opcode_verw),
        .o_mopcode_wait                (w_opcode_wait),
        .o_mopcode_wbinvd              (w_opcode_wbinvd),
        .o_mopcode_wrmsr               (w_opcode_wrmsr),
        .o_mopcode_x87_esc             (w_opcode_x87_esc),
        .o_x87_exe_subop              (w_x87_exe_subop),
        .o_x87_sti                    (w_x87_sti),
        .o_x87_mem_access             (w_x87_mem_access),
        .o_x87_is_store               (w_x87_is_store),
        .o_x87_mem64                  (w_x87_mem64),
        .o_x87_opcode                 (w_x87_opcode),
        .o_x87_int_mem                (w_x87_int_mem),
        .o_mopcode_mmx_any             (w_opcode_mmx_any),
        .o_mopcode_mmx_emms            (w_opcode_mmx_emms),
        .o_mmx_subop                  (w_mmx_subop),
        .o_mmx_mem_store              (w_mmx_mem_store),
        .o_mopcode_mmx_MOVQ            (),
        .o_mopcode_mmx_MOVD            (),
        .o_mopcode_mmx_PADDB           (),
        .o_mopcode_mmx_PADDW           (),
        .o_mopcode_mmx_PADDD           (),
        .o_mopcode_mmx_PADDQ           (),
        .o_mopcode_mmx_PSUBB           (),
        .o_mopcode_mmx_PSUBW           (),
        .o_mopcode_mmx_PSUBD           (),
        .o_mopcode_mmx_PSUBQ           (),
        .o_mopcode_mmx_PADDSB          (),
        .o_mopcode_mmx_PADDSW          (),
        .o_mopcode_mmx_PADDUSB         (),
        .o_mopcode_mmx_PADDUSW         (),
        .o_mopcode_mmx_PSUBSB          (),
        .o_mopcode_mmx_PSUBSW          (),
        .o_mopcode_mmx_PSUBUSB         (),
        .o_mopcode_mmx_PSUBUSW         (),
        .o_mopcode_mmx_PMULLW          (),
        .o_mopcode_mmx_PMULHW          (),
        .o_mopcode_mmx_PMADDWD         (),
        .o_mopcode_mmx_PCMPEQB         (),
        .o_mopcode_mmx_PCMPEQW         (),
        .o_mopcode_mmx_PCMPEQD         (),
        .o_mopcode_mmx_PCMPGTB         (),
        .o_mopcode_mmx_PCMPGTW         (),
        .o_mopcode_mmx_PCMPGTD         (),
        .o_mopcode_mmx_PAND            (),
        .o_mopcode_mmx_PANDN           (),
        .o_mopcode_mmx_POR             (),
        .o_mopcode_mmx_PXOR            (),
        .o_mopcode_mmx_PSLLW           (),
        .o_mopcode_mmx_PSLLD           (),
        .o_mopcode_mmx_PSLLQ           (),
        .o_mopcode_mmx_PSRLW           (),
        .o_mopcode_mmx_PSRLD           (),
        .o_mopcode_mmx_PSRLQ           (),
        .o_mopcode_mmx_PSRAW           (),
        .o_mopcode_mmx_PSRAD           (),
        .o_mopcode_mmx_PSLLW_imm       (),
        .o_mopcode_mmx_PSLLD_imm       (),
        .o_mopcode_mmx_PSLLQ_imm       (),
        .o_mopcode_mmx_PSRLW_imm       (),
        .o_mopcode_mmx_PSRLD_imm       (),
        .o_mopcode_mmx_PSRLQ_imm       (),
        .o_mopcode_mmx_PSRAW_imm       (),
        .o_mopcode_mmx_PSRAD_imm       (),
        .o_mopcode_mmx_PACKSSWB        (),
        .o_mopcode_mmx_PACKSSDW        (),
        .o_mopcode_mmx_PACKUSWB        (),
        .o_mopcode_mmx_PUNPCKHBW       (),
        .o_mopcode_mmx_PUNPCKHWD       (),
        .o_mopcode_mmx_PUNPCKHDQ       (),
        .o_mopcode_mmx_PUNPCKLBW       (),
        .o_mopcode_mmx_PUNPCKLWD       (),
        .o_mopcode_mmx_PUNPCKLDQ       (),
        .o_mopcode_x86_CMOVcc          (w_opcode_x86_CMOVcc),
        .o_mopcode_x86_CMPXCHG8B       (w_opcode_x86_CMPXCHG8B),
        .o_mopcode_x86_SYSENTER        (w_opcode_x86_SYSENTER),
        .o_mopcode_x86_SYSEXIT         (w_opcode_x86_SYSEXIT),
        .o_mopcode_x86_FXSAVE          (w_opcode_x86_FXSAVE),
        .o_mopcode_x86_FXRSTOR         (w_opcode_x86_FXRSTOR),
        .o_mopcode_xadd                (w_opcode_xadd),
        .o_mopcode_xchg_acc            (w_opcode_xchg_acc),
        .o_mopcode_xchg_reg_mem        (w_opcode_xchg_reg_mem),
        .o_mopcode_xlat                (w_opcode_xlat),
        .o_mopcode_xor_imm_to_acc      (w_opcode_xor_imm_to_acc),
        .o_mopcode_xor_imm_to_reg_mem  (w_opcode_xor_imm_to_reg_mem),
        .o_mopcode_xor_reg_mem_to_reg  (w_opcode_xor_reg_mem_to_reg),
        .o_mopcode_xor_reg_to_reg_mem  (w_opcode_xor_reg_to_reg_mem),
        .o_tttn                       (w_tttn),
        .clk                          (clk),
        .rst_n                        (rst_n)
    );

    uop u_uop (
        .i_mopcode_aaa                 (w_opcode_aaa),
        .i_mopcode_aad                 (w_opcode_aad),
        .i_mopcode_aam                 (w_opcode_aam),
        .i_mopcode_aas                 (w_opcode_aas),
        .i_mopcode_adc_reg_to_reg_mem  (w_opcode_adc_reg_to_reg_mem),
        .i_mopcode_adc_reg_mem_to_reg  (w_opcode_adc_reg_mem_to_reg),
        .i_mopcode_adc_imm_to_reg_mem  (w_opcode_adc_imm_to_reg_mem),
        .i_mopcode_adc_imm_to_acc      (w_opcode_adc_imm_to_acc),
        .i_mopcode_add_reg_to_reg_mem  (w_opcode_add_reg_to_reg_mem),
        .i_mopcode_add_reg_mem_to_reg  (w_opcode_add_reg_mem_to_reg),
        .i_mopcode_add_imm_to_reg_mem  (w_opcode_add_imm_to_reg_mem),
        .i_mopcode_add_imm_to_acc      (w_opcode_add_imm_to_acc),
        .i_mopcode_and_reg_to_reg_mem  (w_opcode_and_reg_to_reg_mem),
        .i_mopcode_and_reg_mem_to_reg  (w_opcode_and_reg_mem_to_reg),
        .i_mopcode_and_imm_to_reg_mem  (w_opcode_and_imm_to_reg_mem),
        .i_mopcode_and_imm_to_acc      (w_opcode_and_imm_to_acc),
        .i_mopcode_arpl                (w_opcode_arpl),
        .i_mopcode_bound               (w_opcode_bound),
        .i_mopcode_bsf                 (w_opcode_bsf),
        .i_mopcode_bsr                 (w_opcode_bsr),
        .i_mopcode_bswap               (w_opcode_bswap),
        .i_mopcode_bt_imm              (w_opcode_bt_imm),
        .i_mopcode_bt_reg              (w_opcode_bt_reg),
        .i_mopcode_btc_imm             (w_opcode_btc_imm),
        .i_mopcode_btc_reg             (w_opcode_btc_reg),
        .i_mopcode_btr_imm             (w_opcode_btr_imm),
        .i_mopcode_btr_reg             (w_opcode_btr_reg),
        .i_mopcode_bts_imm             (w_opcode_bts_imm),
        .i_mopcode_bts_reg             (w_opcode_bts_reg),
        .i_mopcode_call_near_direct    (w_opcode_call_near_direct),
        .i_mopcode_call_near_indirect  (w_opcode_call_near_indirect),
        .i_mopcode_call_far_direct     (w_opcode_call_far_direct),
        .i_mopcode_call_far_indirect   (w_opcode_call_far_indirect),
        .i_mopcode_cbw                 (w_opcode_cbw),
        .i_mopcode_cdq                 (w_opcode_cdq),
        .i_mopcode_clc                 (w_opcode_clc),
        .i_mopcode_cld                 (w_opcode_cld),
        .i_mopcode_cli                 (w_opcode_cli),
        .i_mopcode_clts                (w_opcode_clts),
        .i_mopcode_cmc                 (w_opcode_cmc),
        .i_mopcode_cmp_mem_reg         (w_opcode_cmp_mem_reg),
        .i_mopcode_cmp_reg_mem         (w_opcode_cmp_reg_mem),
        .i_mopcode_cmp_imm_reg_mem     (w_opcode_cmp_imm_reg_mem),
        .i_mopcode_cmp_imm_acc         (w_opcode_cmp_imm_acc),
        .i_mopcode_cmps                (w_opcode_cmps),
        .i_mopcode_cmpxchg             (w_opcode_cmpxchg),
        .i_mopcode_cpuid               (w_opcode_cpuid),
        .i_mopcode_cwd                 (w_opcode_cwd),
        .i_mopcode_cwde                (w_opcode_cwde),
        .i_mopcode_daa                 (w_opcode_daa),
        .i_mopcode_das                 (w_opcode_das),
        .i_mopcode_dec_reg_mem         (w_opcode_dec_reg_mem),
        .i_mopcode_dec_reg             (w_opcode_dec_reg),
        .i_mopcode_div                 (w_opcode_div),
        .i_mopcode_hlt                 (w_opcode_hlt),
        .i_mopcode_idiv                (w_opcode_idiv),
        .i_mopcode_imul_acc            (w_opcode_imul_acc),
        .i_mopcode_imul_reg            (w_opcode_imul_reg),
        .i_mopcode_imul_imm            (w_opcode_imul_imm),
        .i_mopcode_in_fixed            (w_opcode_in_fixed),
        .i_mopcode_in_var              (w_opcode_in_var),
        .i_mopcode_inc_reg_mem         (w_opcode_inc_reg_mem),
        .i_mopcode_inc_reg             (w_opcode_inc_reg),
        .i_mopcode_ins                 (w_opcode_ins),
        .i_mopcode_str_w               (w_opcode_str_w),
        .i_mopcode_int_n               (w_opcode_int_n),
        .i_mopcode_int_3               (w_opcode_int_3),
        .i_mopcode_int_4               (w_opcode_int_4),
        .i_mopcode_invd                (w_opcode_invd),
        .i_mopcode_invlpg              (w_opcode_invlpg),
        .i_mopcode_invpcid             (w_opcode_invpcid),
        .i_mopcode_iret                (w_opcode_iret),
        .i_mopcode_jcc_short           (w_opcode_jcc_short),
        .i_mopcode_jcc_near            (w_opcode_jcc_near),
        .i_mopcode_jcxz                (w_opcode_jcxz),
        .i_mopcode_jmp_short           (w_opcode_jmp_short),
        .i_mopcode_jmp_near_direct     (w_opcode_jmp_near_direct),
        .i_mopcode_jmp_near_indirect   (w_opcode_jmp_near_indirect),
        .i_mopcode_jmp_far_direct      (w_opcode_jmp_far_direct),
        .i_mopcode_jmp_far_indirect    (w_opcode_jmp_far_indirect),
        .i_mopcode_lahf                (w_opcode_lahf),
        .i_mopcode_lar                 (w_opcode_lar),
        .i_mopcode_lds                 (w_opcode_lds),
        .i_mopcode_lea                 (w_opcode_lea),
        .i_mopcode_leave               (w_opcode_leave),
        .i_mopcode_enter               (w_opcode_enter),
        .i_mopcode_les                 (w_opcode_les),
        .i_mopcode_lfs                 (w_opcode_lfs),
        .i_mopcode_lgdt                (w_opcode_lgdt),
        .i_mopcode_lgs                 (w_opcode_lgs),
        .i_mopcode_lidt                (w_opcode_lidt),
        .i_mopcode_lldt                (w_opcode_lldt),
        .i_mopcode_lmsw                (w_opcode_lmsw),
        .i_mopcode_lods                (w_opcode_lods),
        .i_mopcode_loop                (w_opcode_loop),
        .i_mopcode_loopz               (w_opcode_loopz),
        .i_mopcode_loopnz              (w_opcode_loopnz),
        .i_mopcode_lsl                 (w_opcode_lsl),
        .i_mopcode_lss                 (w_opcode_lss),
        .i_mopcode_ltr                 (w_opcode_ltr),
        .i_mopcode_mov_reg_to_reg_mem  (w_opcode_mov_reg_to_reg_mem),
        .i_mopcode_mov_reg_mem_to_reg  (w_opcode_mov_reg_mem_to_reg),
        .i_mopcode_mov_imm_to_reg_mem  (w_opcode_mov_imm_to_reg_mem),
        .i_mopcode_mov_imm_to_reg      (w_opcode_mov_imm_to_reg),
        .i_mopcode_mov_mem_to_acc      (w_opcode_mov_mem_to_acc),
        .i_mopcode_mov_acc_to_mem      (w_opcode_mov_acc_to_mem),
        .i_mopcode_mov_cr_from_reg     (w_opcode_mov_cr_from_reg),
        .i_mopcode_mov_reg_from_cr     (w_opcode_mov_reg_from_cr),
        .i_mopcode_mov_dr_from_reg     (w_opcode_mov_dr_from_reg),
        .i_mopcode_mov_reg_from_dr     (w_opcode_mov_reg_from_dr),
        .i_mopcode_mov_tr_from_reg     (w_opcode_mov_tr_from_reg),
        .i_mopcode_mov_reg_from_tr     (w_opcode_mov_reg_from_tr),
        .i_mopcode_mov_reg_mem_to_sreg (w_opcode_mov_reg_mem_to_sreg),
        .i_mopcode_mov_sreg_to_reg_mem (w_opcode_mov_sreg_to_reg_mem),
        .i_mopcode_movbe_mem_reg       (w_opcode_movbe_mem_reg),
        .i_mopcode_movbe_reg_mem       (w_opcode_movbe_reg_mem),
        .i_mopcode_movs                (w_opcode_movs),
        .i_mopcode_movsx               (w_opcode_movsx),
        .i_mopcode_movzx               (w_opcode_movzx),
        .i_mopcode_mul                 (w_opcode_mul),
        .i_mopcode_neg                 (w_opcode_neg),
        .i_mopcode_nop                 (w_opcode_nop),
        .i_mopcode_nop_multibyte       (w_opcode_nop_multibyte),
        .i_mopcode_not                 (w_opcode_not),
        .i_mopcode_or_reg_to_reg_mem   (w_opcode_or_reg_to_reg_mem),
        .i_mopcode_or_reg_mem_to_reg   (w_opcode_or_reg_mem_to_reg),
        .i_mopcode_or_imm_to_reg_mem   (w_opcode_or_imm_to_reg_mem),
        .i_mopcode_or_imm_to_acc       (w_opcode_or_imm_to_acc),
        .i_mopcode_out_fixed           (w_opcode_out_fixed),
        .i_mopcode_out_var             (w_opcode_out_var),
        .i_mopcode_outs                (w_opcode_outs),
        .i_mopcode_pop_reg_mem         (w_opcode_pop_reg_mem),
        .i_mopcode_pop_reg             (w_opcode_pop_reg),
        .i_mopcode_pop_sreg_2          (w_opcode_pop_sreg_2),
        .i_mopcode_pop_sreg_3          (w_opcode_pop_sreg_3),
        .i_mopcode_popa                (w_opcode_popa),
        .i_mopcode_popf                (w_opcode_popf),
        .i_mopcode_push_reg_mem        (w_opcode_push_reg_mem),
        .i_mopcode_push_reg            (w_opcode_push_reg),
        .i_mopcode_push_sreg_2         (w_opcode_push_sreg_2),
        .i_mopcode_push_sreg_3         (w_opcode_push_sreg_3),
        .i_mopcode_push_imm            (w_opcode_push_imm),
        .i_mopcode_pusha               (w_opcode_pusha),
        .i_mopcode_pushf               (w_opcode_pushf),
        .i_mopcode_rcl_1               (w_opcode_rcl_1),
        .i_mopcode_rcl_cl              (w_opcode_rcl_cl),
        .i_mopcode_rcl_imm             (w_opcode_rcl_imm),
        .i_mopcode_rcr_1               (w_opcode_rcr_1),
        .i_mopcode_rcr_cl              (w_opcode_rcr_cl),
        .i_mopcode_rcr_imm             (w_opcode_rcr_imm),
        .i_mopcode_rdmsr               (w_opcode_rdmsr),
        .i_mopcode_rdpmc               (w_opcode_rdpmc),
        .i_mopcode_rdtsc               (w_opcode_rdtsc),
        .i_mopcode_rdtscp              (w_opcode_rdtscp),
        .i_mopcode_ret_near            (w_opcode_ret_near),
        .i_mopcode_ret_near_imm        (w_opcode_ret_near_imm),
        .i_mopcode_ret_far             (w_opcode_ret_far),
        .i_mopcode_ret_far_imm         (w_opcode_ret_far_imm),
        .i_mopcode_rol_1               (w_opcode_rol_1),
        .i_mopcode_rol_cl              (w_opcode_rol_cl),
        .i_mopcode_rol_imm             (w_opcode_rol_imm),
        .i_mopcode_ror_1               (w_opcode_ror_1),
        .i_mopcode_ror_cl              (w_opcode_ror_cl),
        .i_mopcode_ror_imm             (w_opcode_ror_imm),
        .i_mopcode_rsm                 (w_opcode_rsm),
        .i_mopcode_sahf                (w_opcode_sahf),
        .i_mopcode_sar_1               (w_opcode_sar_1),
        .i_mopcode_sar_cl              (w_opcode_sar_cl),
        .i_mopcode_sar_imm             (w_opcode_sar_imm),
        .i_mopcode_sbb_reg_to_reg_mem  (w_opcode_sbb_reg_to_reg_mem),
        .i_mopcode_sbb_reg_mem_to_reg  (w_opcode_sbb_reg_mem_to_reg),
        .i_mopcode_sbb_imm_to_reg_mem  (w_opcode_sbb_imm_to_reg_mem),
        .i_mopcode_sbb_imm_to_acc      (w_opcode_sbb_imm_to_acc),
        .i_mopcode_scas                (w_opcode_scas),
        .i_mopcode_setcc               (w_opcode_setcc),
        .i_mopcode_sgdt                (w_opcode_sgdt),
        .i_mopcode_shl_1               (w_opcode_shl_1),
        .i_mopcode_shl_cl              (w_opcode_shl_cl),
        .i_mopcode_shl_imm             (w_opcode_shl_imm),
        .i_mopcode_shld_imm            (w_opcode_shld_imm),
        .i_mopcode_shld_cl             (w_opcode_shld_cl),
        .i_mopcode_shr_1               (w_opcode_shr_1),
        .i_mopcode_shr_cl              (w_opcode_shr_cl),
        .i_mopcode_shr_imm             (w_opcode_shr_imm),
        .i_mopcode_shrd_imm            (w_opcode_shrd_imm),
        .i_mopcode_shrd_cl             (w_opcode_shrd_cl),
        .i_mopcode_sidt                (w_opcode_sidt),
        .i_mopcode_sldt                (w_opcode_sldt),
        .i_mopcode_smsw                (w_opcode_smsw),
        .i_mopcode_stc                 (w_opcode_stc),
        .i_mopcode_std                 (w_opcode_std),
        .i_mopcode_sti                 (w_opcode_sti),
        .i_mopcode_stos                (w_opcode_stos),
        .i_mopcode_str                 (w_opcode_str),
        .i_mopcode_sub_reg_to_reg_mem  (w_opcode_sub_reg_to_reg_mem),
        .i_mopcode_sub_reg_mem_to_reg  (w_opcode_sub_reg_mem_to_reg),
        .i_mopcode_sub_imm_to_reg_mem  (w_opcode_sub_imm_to_reg_mem),
        .i_mopcode_sub_imm_to_acc      (w_opcode_sub_imm_to_acc),
        .i_mopcode_test_reg_mem        (w_opcode_test_reg_mem),
        .i_mopcode_test_imm_reg_mem    (w_opcode_test_imm_reg_mem),
        .i_mopcode_test_imm_acc        (w_opcode_test_imm_acc),
        .i_mopcode_ud0                 (w_opcode_ud0),
        .i_mopcode_ud1                 (w_opcode_ud1),
        .i_mopcode_ud2                 (w_opcode_ud2),
        .i_mopcode_verr                (w_opcode_verr),
        .i_mopcode_verw                (w_opcode_verw),
        .i_mopcode_wait                (w_opcode_wait),
        .i_mopcode_wbinvd              (w_opcode_wbinvd),
        .i_mopcode_wrmsr               (w_opcode_wrmsr),
        .i_mopcode_xadd                (w_opcode_xadd),
        .i_mopcode_xchg_reg_mem        (w_opcode_xchg_reg_mem),
        .i_mopcode_xchg_acc            (w_opcode_xchg_acc),
        .i_mopcode_xlat                (w_opcode_xlat),
        .i_mopcode_xor_reg_to_reg_mem  (w_opcode_xor_reg_to_reg_mem),
        .i_mopcode_xor_reg_mem_to_reg  (w_opcode_xor_reg_mem_to_reg),
        .i_mopcode_xor_imm_to_reg_mem  (w_opcode_xor_imm_to_reg_mem),
        .i_mopcode_xor_imm_to_acc      (w_opcode_xor_imm_to_acc),
        .i_mopcode_x87_esc             (w_opcode_x87_esc),
        .i_x87_exe_subop              (w_x87_exe_subop),
        .i_x87_sti                    (w_x87_sti),
        .i_x87_mem_access             (w_x87_mem_access),
        .i_x87_is_store               (w_x87_is_store),
        .i_x87_mem64                  (w_x87_mem64),
        .i_x87_opcode                 (w_x87_opcode),
        .i_x87_int_mem                (w_x87_int_mem),
        .i_mopcode_mmx_any             (w_opcode_mmx_any),
        .i_mopcode_mmx_emms            (w_opcode_mmx_emms),
        .i_mmx_subop                  (w_mmx_subop),
        .i_mmx_mem_store              (w_mmx_mem_store),
        .i_mopcode_x86_CMOVcc          (w_opcode_x86_CMOVcc),
        .i_mopcode_x86_CMPXCHG8B       (w_opcode_x86_CMPXCHG8B),
        .i_mopcode_x86_SYSENTER        (w_opcode_x86_SYSENTER),
        .i_mopcode_x86_SYSEXIT         (w_opcode_x86_SYSEXIT),
        .i_mopcode_x86_FXSAVE          (w_opcode_x86_FXSAVE),
        .i_mopcode_x86_FXRSTOR         (w_opcode_x86_FXRSTOR),
        .i_tttn                       (w_tttn),
        .i_eee                        (w_eee),
        .i_insn_eip                   (eip),
        .i_insn_len                   (consume),
        .i_dec_displacement           (w_dec_displacement),
        .i_dec_immediate              (w_dec_immediate),
        .i_dec_base_reg_is_present    (w_dec_base_reg_is_present),
        .i_dec_base_reg_index         (w_dec_base_reg_index),
        .i_dec_index_reg_is_present   (w_dec_index_reg_is_present),
        .i_dec_index_reg_index        (w_dec_index_reg_index),
        .i_dec_segment_reg_index      (w_dec_segment_reg_index),
        .i_dec_target_sreg_index      (w_dec_target_sreg_index),
        .i_dec_sib_scale_factor       (w_dec_sib_scale_factor),
        .i_dec_modrm_mod              (w_dec_modrm_mod),
        .i_gpr_bit_width              (w_gpr_bit_width),
        .i_dec_rep                    (w_dec_rep),
        .i_dec_repne                  (w_dec_repne),
        .i_dec_lock                   (w_dec_lock),
        .i_dec_opsz_32                (w_dec_opsz_32),
        .i_dec_addrsz_32              (w_dec_addrsz_32),
        .i_stage2_valid               (uop_stage2_valid),
        .i_stage2_fire            (ifu_dec_fire_raw),
        .i_flush                  (flush),
        .o_stage2_ready           (uop_stage2_ready),
        .o_stage_valid            (valid),
        .o_uop                    (uop_data),
        .i_stage4_ready           (reg_ready),
        .clk                      (clk),
        .rst_n                    (rst_n)
    );



    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic issue(input logic [23: 0] bytes, input logic [3: 0] length);
        instruction       = '0;
        instruction[0]    = bytes[7: 0];
        instruction[1]    = bytes[15: 8];
        instruction[2]    = bytes[23:16];
        count             = {2'b00, length};
        instruction_valid = 1'b1;
        #1;
        if (!valid || dec_fire || uop_stage2_ready || dec_error || consume != length)
            $fatal(1, "FAIL: stalled decode");
    endtask

    task automatic consume_uop;
        reg_ready = 1'b1;
        #1;
        if (!dec_fire || !valid)
            $fatal(1, "FAIL: transfer handshake");
        @(negedge clk);
        instruction_valid = 1'b0;
        count = '0;
        reg_ready = 1'b0;
    endtask

    initial begin
        rst_n             = 1'b0;
        instruction       = '0;
        instruction_valid = 1'b0;
        count             = '0;
        eip               = 32'h1000;
        flush             = 1'b0;
        reg_ready         = 1'b0;
        stall             = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        issue(24'h000090, 4'd1);
        if (!valid || uop_data.uopcode !== `UOP_NOP || uop_data.uop_insn_eip !== 32'h1000)
            $fatal(1, "FAIL: NOP conversion");
        repeat (2) @(negedge clk);
        if (!valid || uop_data.uopcode !== `UOP_NOP)
            $fatal(1, "FAIL: uop changed while stalled");
        consume_uop();
        eip = 32'h1001;
        issue(24'h1234B8, 4'd3);
        if (!valid || uop_data.uopcode !== `UOP_MOV || uop_data.uop_immediate[15:0] !== 16'h1234 ||
            uop_data.uop_insn_eip !== 32'h1001 || uop_data.uop_next_eip !== 32'h1004)
            $fatal(1, "FAIL: immediate conversion");
        flush = 1'b1;
        reg_ready = 1'b1;
        #1;
        if (dec_fire || !valid)
            $fatal(1, "FAIL: flush must prevent decode consumption");
        @(negedge clk);
        instruction_valid = 1'b0;
        #1;
        if (valid)
            $fatal(1, "FAIL: invalid uop still visible");
        $display("uop_tb PASS");
        $finish;
    end
    if (1) begin : decode_checks
        logic nop, move, decode_valid;
        logic stage_ready, stage_valid, exu_ready, decode_flush;
        micro_op_t uop;
        uop dut (
            .i_mopcode_aaa                 ('0),
            .i_mopcode_aad                 ('0),
            .i_mopcode_aam                 ('0),
            .i_mopcode_aas                 ('0),
            .i_mopcode_adc_reg_to_reg_mem  ('0),
            .i_mopcode_adc_reg_mem_to_reg  ('0),
            .i_mopcode_adc_imm_to_reg_mem  ('0),
            .i_mopcode_adc_imm_to_acc      ('0),
            .i_mopcode_add_reg_to_reg_mem  ('0),
            .i_mopcode_add_reg_mem_to_reg  ('0),
            .i_mopcode_add_imm_to_reg_mem  ('0),
            .i_mopcode_add_imm_to_acc      ('0),
            .i_mopcode_and_reg_to_reg_mem  ('0),
            .i_mopcode_and_reg_mem_to_reg  ('0),
            .i_mopcode_and_imm_to_reg_mem  ('0),
            .i_mopcode_and_imm_to_acc      ('0),
            .i_mopcode_arpl                ('0),
            .i_mopcode_bound               ('0),
            .i_mopcode_bsf                 ('0),
            .i_mopcode_bsr                 ('0),
            .i_mopcode_bswap               ('0),
            .i_mopcode_bt_imm              ('0),
            .i_mopcode_bt_reg              ('0),
            .i_mopcode_btc_imm             ('0),
            .i_mopcode_btc_reg             ('0),
            .i_mopcode_btr_imm             ('0),
            .i_mopcode_btr_reg             ('0),
            .i_mopcode_bts_imm             ('0),
            .i_mopcode_bts_reg             ('0),
            .i_mopcode_call_near_direct    ('0),
            .i_mopcode_call_near_indirect  ('0),
            .i_mopcode_call_far_direct     ('0),
            .i_mopcode_call_far_indirect   ('0),
            .i_mopcode_cbw                 ('0),
            .i_mopcode_cdq                 ('0),
            .i_mopcode_clc                 ('0),
            .i_mopcode_cld                 ('0),
            .i_mopcode_cli                 ('0),
            .i_mopcode_clts                ('0),
            .i_mopcode_cmc                 ('0),
            .i_mopcode_cmp_mem_reg         ('0),
            .i_mopcode_cmp_reg_mem         ('0),
            .i_mopcode_cmp_imm_reg_mem     ('0),
            .i_mopcode_cmp_imm_acc         ('0),
            .i_mopcode_cmps                ('0),
            .i_mopcode_cmpxchg             ('0),
            .i_mopcode_cpuid               ('0),
            .i_mopcode_cwd                 ('0),
            .i_mopcode_cwde                ('0),
            .i_mopcode_daa                 ('0),
            .i_mopcode_das                 ('0),
            .i_mopcode_dec_reg_mem         ('0),
            .i_mopcode_dec_reg             ('0),
            .i_mopcode_div                 ('0),
            .i_mopcode_hlt                 ('0),
            .i_mopcode_idiv                ('0),
            .i_mopcode_imul_acc            ('0),
            .i_mopcode_imul_reg            ('0),
            .i_mopcode_imul_imm            ('0),
            .i_mopcode_in_fixed            ('0),
            .i_mopcode_in_var              ('0),
            .i_mopcode_inc_reg_mem         ('0),
            .i_mopcode_inc_reg             ('0),
            .i_mopcode_ins                 ('0),
            .i_mopcode_str_w               ('0),
            .i_mopcode_int_n               ('0),
            .i_mopcode_int_3               ('0),
            .i_mopcode_int_4               ('0),
            .i_mopcode_invd                ('0),
            .i_mopcode_invlpg              ('0),
            .i_mopcode_invpcid             ('0),
            .i_mopcode_iret                ('0),
            .i_mopcode_jcc_short           ('0),
            .i_mopcode_jcc_near            ('0),
            .i_mopcode_jcxz                ('0),
            .i_mopcode_jmp_short           ('0),
            .i_mopcode_jmp_near_direct     ('0),
            .i_mopcode_jmp_near_indirect   ('0),
            .i_mopcode_jmp_far_direct      ('0),
            .i_mopcode_jmp_far_indirect    ('0),
            .i_mopcode_lahf                ('0),
            .i_mopcode_lar                 ('0),
            .i_mopcode_lds                 ('0),
            .i_mopcode_lea                 ('0),
            .i_mopcode_leave               ('0),
            .i_mopcode_enter               ('0),
            .i_mopcode_les                 ('0),
            .i_mopcode_lfs                 ('0),
            .i_mopcode_lgdt                ('0),
            .i_mopcode_lgs                 ('0),
            .i_mopcode_lidt                ('0),
            .i_mopcode_lldt                ('0),
            .i_mopcode_lmsw                ('0),
            .i_mopcode_lods                ('0),
            .i_mopcode_loop                ('0),
            .i_mopcode_loopz               ('0),
            .i_mopcode_loopnz              ('0),
            .i_mopcode_lsl                 ('0),
            .i_mopcode_lss                 ('0),
            .i_mopcode_ltr                 ('0),
            .i_mopcode_mov_reg_to_reg_mem  ('0),
            .i_mopcode_mov_reg_mem_to_reg  ('0),
            .i_mopcode_mov_imm_to_reg_mem  ('0),
            .i_mopcode_mov_imm_to_reg      (move),
            .i_mopcode_mov_mem_to_acc      ('0),
            .i_mopcode_mov_acc_to_mem      ('0),
            .i_mopcode_mov_cr_from_reg     ('0),
            .i_mopcode_mov_reg_from_cr     ('0),
            .i_mopcode_mov_dr_from_reg     ('0),
            .i_mopcode_mov_reg_from_dr     ('0),
            .i_mopcode_mov_tr_from_reg     ('0),
            .i_mopcode_mov_reg_from_tr     ('0),
            .i_mopcode_mov_reg_mem_to_sreg ('0),
            .i_mopcode_mov_sreg_to_reg_mem ('0),
            .i_mopcode_movbe_mem_reg       ('0),
            .i_mopcode_movbe_reg_mem       ('0),
            .i_mopcode_movs                ('0),
            .i_mopcode_movsx               ('0),
            .i_mopcode_movzx               ('0),
            .i_mopcode_mul                 ('0),
            .i_mopcode_neg                 ('0),
            .i_mopcode_nop                 (nop),
            .i_mopcode_nop_multibyte       ('0),
            .i_mopcode_not                 ('0),
            .i_mopcode_or_reg_to_reg_mem   ('0),
            .i_mopcode_or_reg_mem_to_reg   ('0),
            .i_mopcode_or_imm_to_reg_mem   ('0),
            .i_mopcode_or_imm_to_acc       ('0),
            .i_mopcode_out_fixed           ('0),
            .i_mopcode_out_var             ('0),
            .i_mopcode_outs                ('0),
            .i_mopcode_pop_reg_mem         ('0),
            .i_mopcode_pop_reg             ('0),
            .i_mopcode_pop_sreg_2          ('0),
            .i_mopcode_pop_sreg_3          ('0),
            .i_mopcode_popa                ('0),
            .i_mopcode_popf                ('0),
            .i_mopcode_push_reg_mem        ('0),
            .i_mopcode_push_reg            ('0),
            .i_mopcode_push_sreg_2         ('0),
            .i_mopcode_push_sreg_3         ('0),
            .i_mopcode_push_imm            ('0),
            .i_mopcode_pusha               ('0),
            .i_mopcode_pushf               ('0),
            .i_mopcode_rcl_1               ('0),
            .i_mopcode_rcl_cl              ('0),
            .i_mopcode_rcl_imm             ('0),
            .i_mopcode_rcr_1               ('0),
            .i_mopcode_rcr_cl              ('0),
            .i_mopcode_rcr_imm             ('0),
            .i_mopcode_rdmsr               ('0),
            .i_mopcode_rdpmc               ('0),
            .i_mopcode_rdtsc               ('0),
            .i_mopcode_rdtscp              ('0),
            .i_mopcode_ret_near            ('0),
            .i_mopcode_ret_near_imm        ('0),
            .i_mopcode_ret_far             ('0),
            .i_mopcode_ret_far_imm         ('0),
            .i_mopcode_rol_1               ('0),
            .i_mopcode_rol_cl              ('0),
            .i_mopcode_rol_imm             ('0),
            .i_mopcode_ror_1               ('0),
            .i_mopcode_ror_cl              ('0),
            .i_mopcode_ror_imm             ('0),
            .i_mopcode_rsm                 ('0),
            .i_mopcode_sahf                ('0),
            .i_mopcode_sar_1               ('0),
            .i_mopcode_sar_cl              ('0),
            .i_mopcode_sar_imm             ('0),
            .i_mopcode_sbb_reg_to_reg_mem  ('0),
            .i_mopcode_sbb_reg_mem_to_reg  ('0),
            .i_mopcode_sbb_imm_to_reg_mem  ('0),
            .i_mopcode_sbb_imm_to_acc      ('0),
            .i_mopcode_scas                ('0),
            .i_mopcode_setcc               ('0),
            .i_mopcode_sgdt                ('0),
            .i_mopcode_shl_1               ('0),
            .i_mopcode_shl_cl              ('0),
            .i_mopcode_shl_imm             ('0),
            .i_mopcode_shld_imm            ('0),
            .i_mopcode_shld_cl             ('0),
            .i_mopcode_shr_1               ('0),
            .i_mopcode_shr_cl              ('0),
            .i_mopcode_shr_imm             ('0),
            .i_mopcode_shrd_imm            ('0),
            .i_mopcode_shrd_cl             ('0),
            .i_mopcode_sidt                ('0),
            .i_mopcode_sldt                ('0),
            .i_mopcode_smsw                ('0),
            .i_mopcode_stc                 ('0),
            .i_mopcode_std                 ('0),
            .i_mopcode_sti                 ('0),
            .i_mopcode_stos                ('0),
            .i_mopcode_str                 ('0),
            .i_mopcode_sub_reg_to_reg_mem  ('0),
            .i_mopcode_sub_reg_mem_to_reg  ('0),
            .i_mopcode_sub_imm_to_reg_mem  ('0),
            .i_mopcode_sub_imm_to_acc      ('0),
            .i_mopcode_test_reg_mem        ('0),
            .i_mopcode_test_imm_reg_mem    ('0),
            .i_mopcode_test_imm_acc        ('0),
            .i_mopcode_ud0                 ('0),
            .i_mopcode_ud1                 ('0),
            .i_mopcode_ud2                 ('0),
            .i_mopcode_verr                ('0),
            .i_mopcode_verw                ('0),
            .i_mopcode_wait                ('0),
            .i_mopcode_wbinvd              ('0),
            .i_mopcode_wrmsr               ('0),
            .i_mopcode_xadd                ('0),
            .i_mopcode_xchg_reg_mem        ('0),
            .i_mopcode_xchg_acc            ('0),
            .i_mopcode_xlat                ('0),
            .i_mopcode_xor_reg_to_reg_mem  ('0),
            .i_mopcode_xor_reg_mem_to_reg  ('0),
            .i_mopcode_xor_imm_to_reg_mem  ('0),
            .i_mopcode_xor_imm_to_acc      ('0),
            .i_mopcode_x87_esc             ('0),
            .i_x87_exe_subop              ('0),
            .i_x87_sti                    ('0),
            .i_x87_mem_access             ('0),
            .i_x87_is_store               ('0),
            .i_x87_mem64                  ('0),
            .i_x87_opcode                 ('0),
            .i_x87_int_mem                ('0),
            .i_mopcode_mmx_any             ('0),
            .i_mopcode_mmx_emms            ('0),
            .i_mmx_subop                  ('0),
            .i_mmx_mem_store              ('0),
            .i_mopcode_x86_CMOVcc          ('0),
            .i_mopcode_x86_CMPXCHG8B       ('0),
            .i_mopcode_x86_SYSENTER        ('0),
            .i_mopcode_x86_SYSEXIT         ('0),
            .i_mopcode_x86_FXSAVE          ('0),
            .i_mopcode_x86_FXRSTOR         ('0),
            .i_tttn                       ('0),
            .i_eee                        ('0),
            .i_insn_eip                   (32'h1000),
            .i_insn_len                   (4'd3),
            .i_dec_displacement           ('0),
            .i_dec_immediate              (32'h1234),
            .i_dec_base_reg_is_present    (1'b1),
            .i_dec_base_reg_index         (3'd1),
            .i_dec_index_reg_is_present   ('0),
            .i_dec_index_reg_index        ('0),
            .i_dec_segment_reg_index      ('0),
            .i_dec_target_sreg_index      ('0),
            .i_dec_sib_scale_factor       ('0),
            .i_dec_modrm_mod              ('0),
            .i_gpr_bit_width              (`bit_width_gpr_16),
            .i_dec_rep                    ('0),
            .i_dec_repne                  ('0),
            .i_dec_lock                   ('0),
            .i_dec_opsz_32                ('0),
            .i_dec_addrsz_32              ('0),
            .i_stage2_valid               (decode_valid),
            .i_stage2_fire                (1'b0),
            .i_flush                      (decode_flush),
            .o_stage2_ready               (stage_ready),
            .o_stage_valid                (stage_valid),
            .i_stage4_ready               (exu_ready),
            .clk                          (1'b0),
            .rst_n                        (1'b1),
            .o_uop                        (uop)
        );

        initial begin
            exu_ready = 1'b0;
            decode_flush = 1'b0;
            nop = 1'b1;
            move = 1'b0;
            decode_valid = 1'b1;
            #1;
            if (!uop.uop_valid || uop.uopcode !== `UOP_NOP)
                $fatal(1, "FAIL: NOP conversion");
            if (stage_ready || !stage_valid)
                $fatal(1, "FAIL: stalled transfer");
            exu_ready = 1'b1;
            decode_flush = 1'b1;
            nop = 1'b0;
            move = 1'b1;
            #1;
            if (!uop.uop_valid || uop.uopcode !== `UOP_MOV || !uop.uop_has_imm ||
                uop.uop_immediate !== 32'h1234 || uop.uop_dest_reg !== 3'd1 ||
                uop.uop_next_eip !== 32'h1003)
                $fatal(1, "FAIL: immediate register move");
            if (!stage_ready || !stage_valid)
                $fatal(1, "FAIL: branch transfer during flush");
            decode_valid = 1'b0;
            #1;
            if (uop.uop_valid)
                $fatal(1, "FAIL: invalid decode generated a valid uop");

        end
    end
endmodule
