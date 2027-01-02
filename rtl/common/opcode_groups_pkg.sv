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
//  File       : opcode_groups_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:12:34 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Group decoded macro-opcode and micro-opcode predicates by function.
// ----------------------------------------------------------------------------
//  Description:
//  Packed groups retain individual decode bits and execution predicates.
//  Each field keeps its original meaning and can be used independently.
// ============================================================================
package opcode_groups_pkg;
    typedef struct packed {
        logic op_aaa;
        logic op_aad;
        logic op_aam;
        logic op_aas;
        logic op_adc_reg_to_reg_mem;
        logic op_adc_reg_mem_to_reg;
        logic op_adc_imm_to_reg_mem;
        logic op_adc_imm_to_acc;
        logic op_add_reg_to_reg_mem;
        logic op_add_reg_mem_to_reg;
        logic op_add_imm_to_reg_mem;
        logic op_add_imm_to_acc;
        logic op_cmp_mem_reg;
        logic op_cmp_reg_mem;
        logic op_cmp_imm_reg_mem;
        logic op_cmp_imm_acc;
        logic op_daa;
        logic op_das;
        logic op_dec_reg_mem;
        logic op_dec_reg;
        logic op_div;
        logic op_idiv;
        logic op_imul_acc;
        logic op_imul_reg;
        logic op_imul_imm;
        logic op_inc_reg_mem;
        logic op_inc_reg;
        logic op_mul;
        logic op_neg;
        logic op_sbb_reg_to_reg_mem;
        logic op_sbb_reg_mem_to_reg;
        logic op_sbb_imm_to_reg_mem;
        logic op_sbb_imm_to_acc;
        logic op_sub_reg_to_reg_mem;
        logic op_sub_reg_mem_to_reg;
        logic op_sub_imm_to_reg_mem;
        logic op_sub_imm_to_acc;
        logic op_xadd;
        logic op_x86_CMPXCHG8B;
    } mopcode_arithmetic_t;

    typedef struct packed {
        logic op_and_reg_to_reg_mem;
        logic op_and_reg_mem_to_reg;
        logic op_and_imm_to_reg_mem;
        logic op_and_imm_to_acc;
        logic op_not;
        logic op_or_reg_to_reg_mem;
        logic op_or_reg_mem_to_reg;
        logic op_or_imm_to_reg_mem;
        logic op_or_imm_to_acc;
        logic op_test_reg_mem;
        logic op_test_imm_reg_mem;
        logic op_test_imm_acc;
        logic op_xor_reg_to_reg_mem;
        logic op_xor_reg_mem_to_reg;
        logic op_xor_imm_to_reg_mem;
        logic op_xor_imm_to_acc;
    } mopcode_logic_ops_t;

    typedef struct packed {
        logic op_bsf;
        logic op_bsr;
        logic op_bswap;
        logic op_bt_imm;
        logic op_bt_reg;
        logic op_btc_imm;
        logic op_btc_reg;
        logic op_btr_imm;
        logic op_btr_reg;
        logic op_bts_imm;
        logic op_bts_reg;
    } mopcode_bit_ops_t;

    typedef struct packed {
        logic op_rcl_1;
        logic op_rcl_cl;
        logic op_rcl_imm;
        logic op_rcr_1;
        logic op_rcr_cl;
        logic op_rcr_imm;
        logic op_rol_1;
        logic op_rol_cl;
        logic op_rol_imm;
        logic op_ror_1;
        logic op_ror_cl;
        logic op_ror_imm;
        logic op_sar_1;
        logic op_sar_cl;
        logic op_sar_imm;
        logic op_shl_1;
        logic op_shl_cl;
        logic op_shl_imm;
        logic op_shld_imm;
        logic op_shld_cl;
        logic op_shr_1;
        logic op_shr_cl;
        logic op_shr_imm;
        logic op_shrd_imm;
        logic op_shrd_cl;
    } mopcode_shift_t;

    typedef struct packed {
        logic op_cbw;
        logic op_cdq;
        logic op_cmpxchg;
        logic op_cwd;
        logic op_cwde;
        logic op_lahf;
        logic op_lar;
        logic op_lds;
        logic op_lea;
        logic op_les;
        logic op_lfs;
        logic op_lgs;
        logic op_lsl;
        logic op_lss;
        logic op_mov_reg_to_reg_mem;
        logic op_mov_reg_mem_to_reg;
        logic op_mov_imm_to_reg_mem;
        logic op_mov_imm_to_reg;
        logic op_mov_mem_to_acc;
        logic op_mov_acc_to_mem;
        logic op_mov_cr_from_reg;
        logic op_mov_reg_from_cr;
        logic op_mov_dr_from_reg;
        logic op_mov_reg_from_dr;
        logic op_mov_tr_from_reg;
        logic op_mov_reg_from_tr;
        logic op_mov_reg_mem_to_sreg;
        logic op_mov_sreg_to_reg_mem;
        logic op_movbe_mem_reg;
        logic op_movbe_reg_mem;
        logic op_movsx;
        logic op_movzx;
        logic op_sahf;
        logic op_setcc;
        logic op_xchg_reg_mem;
        logic op_xchg_acc;
        logic op_x86_CMOVcc;
        logic op_xlat;
    } mopcode_data_t;

    typedef struct packed {
        logic op_call_near_direct;
        logic op_call_near_indirect;
        logic op_call_far_direct;
        logic op_call_far_indirect;
        logic op_int_n;
        logic op_int_3;
        logic op_int_4;
        logic op_iret;
        logic op_jcc_short;
        logic op_jcc_near;
        logic op_jcxz;
        logic op_jmp_short;
        logic op_jmp_near_direct;
        logic op_jmp_near_indirect;
        logic op_jmp_far_direct;
        logic op_jmp_far_indirect;
        logic op_loop;
        logic op_loopz;
        logic op_loopnz;
        logic op_ret_near;
        logic op_ret_near_imm;
        logic op_ret_far;
        logic op_ret_far_imm;
        logic op_x86_SYSENTER;
        logic op_x86_SYSEXIT;
    } mopcode_control_t;

    typedef struct packed {
        logic op_enter;
        logic op_leave;
        logic op_pop_reg_mem;
        logic op_pop_reg;
        logic op_pop_sreg_2;
        logic op_pop_sreg_3;
        logic op_popa;
        logic op_popf;
        logic op_push_reg_mem;
        logic op_push_reg;
        logic op_push_sreg_2;
        logic op_push_sreg_3;
        logic op_push_imm;
        logic op_pusha;
        logic op_pushf;
    } mopcode_stack_t;

    typedef struct packed {
        logic op_cmps;
        logic op_ins;
        logic op_str_w;
        logic op_lods;
        logic op_movs;
        logic op_outs;
        logic op_scas;
        logic op_stos;
    } mopcode_string_ops_t;

    typedef struct packed {
        logic op_arpl;
        logic op_bound;
        logic op_clc;
        logic op_cld;
        logic op_cli;
        logic op_clts;
        logic op_cmc;
        logic op_cpuid;
        logic op_hlt;
        logic op_in_fixed;
        logic op_in_var;
        logic op_invd;
        logic op_invlpg;
        logic op_invpcid;
        logic op_lgdt;
        logic op_lidt;
        logic op_lldt;
        logic op_lmsw;
        logic op_ltr;
        logic op_out_fixed;
        logic op_out_var;
        logic op_rdmsr;
        logic op_rdpmc;
        logic op_rdtsc;
        logic op_rdtscp;
        logic op_rsm;
        logic op_sgdt;
        logic op_sidt;
        logic op_sldt;
        logic op_smsw;
        logic op_stc;
        logic op_std;
        logic op_sti;
        logic op_str;
        logic op_ud0;
        logic op_ud1;
        logic op_ud2;
        logic op_verr;
        logic op_verw;
        logic op_wait;
        logic op_wbinvd;
        logic op_wrmsr;
        logic op_nop;
        logic op_nop_multibyte;
        logic op_x86_FXSAVE;
        logic op_x86_FXRSTOR;
    } mopcode_system_ops_t;

    typedef struct packed {
        logic op_x87_esc;
    } mopcode_x87_t;

    typedef struct packed {
        logic op_mmx_any;
        logic op_mmx_emms;
        logic op_mmx_MOVQ;
        logic op_mmx_MOVD;
        logic op_mmx_PADDB;
        logic op_mmx_PADDW;
        logic op_mmx_PADDD;
        logic op_mmx_PADDQ;
        logic op_mmx_PSUBB;
        logic op_mmx_PSUBW;
        logic op_mmx_PSUBD;
        logic op_mmx_PSUBQ;
        logic op_mmx_PADDSB;
        logic op_mmx_PADDSW;
        logic op_mmx_PADDUSB;
        logic op_mmx_PADDUSW;
        logic op_mmx_PSUBSB;
        logic op_mmx_PSUBSW;
        logic op_mmx_PSUBUSB;
        logic op_mmx_PSUBUSW;
        logic op_mmx_PMULLW;
        logic op_mmx_PMULHW;
        logic op_mmx_PMADDWD;
        logic op_mmx_PCMPEQB;
        logic op_mmx_PCMPEQW;
        logic op_mmx_PCMPEQD;
        logic op_mmx_PCMPGTB;
        logic op_mmx_PCMPGTW;
        logic op_mmx_PCMPGTD;
        logic op_mmx_PAND;
        logic op_mmx_PANDN;
        logic op_mmx_POR;
        logic op_mmx_PXOR;
        logic op_mmx_PSLLW;
        logic op_mmx_PSLLD;
        logic op_mmx_PSLLQ;
        logic op_mmx_PSRLW;
        logic op_mmx_PSRLD;
        logic op_mmx_PSRLQ;
        logic op_mmx_PSRAW;
        logic op_mmx_PSRAD;
        logic op_mmx_PSLLW_imm;
        logic op_mmx_PSLLD_imm;
        logic op_mmx_PSLLQ_imm;
        logic op_mmx_PSRLW_imm;
        logic op_mmx_PSRLD_imm;
        logic op_mmx_PSRLQ_imm;
        logic op_mmx_PSRAW_imm;
        logic op_mmx_PSRAD_imm;
        logic op_mmx_PACKSSWB;
        logic op_mmx_PACKSSDW;
        logic op_mmx_PACKUSWB;
        logic op_mmx_PUNPCKHBW;
        logic op_mmx_PUNPCKHWD;
        logic op_mmx_PUNPCKHDQ;
        logic op_mmx_PUNPCKLBW;
        logic op_mmx_PUNPCKLWD;
        logic op_mmx_PUNPCKLDQ;
    } mopcode_mmx_t;

    typedef struct packed {
        mopcode_arithmetic_t arithmetic;
        mopcode_logic_ops_t logic_ops;
        mopcode_bit_ops_t bit_ops;
        mopcode_shift_t shift;
        mopcode_data_t data;
        mopcode_control_t control;
        mopcode_stack_t stack_ops;
        mopcode_string_ops_t string_ops;
        mopcode_system_ops_t system_ops;
        mopcode_x87_t x87;
        mopcode_mmx_t mmx;
    } mopcode_t;

    typedef struct packed {
        logic op_cmpxchg8b;
        logic op_cmp;
        logic op_neg;
        logic op_sbb;
        logic op_mul;
        logic op_sub;
        logic op_dec;
        logic op_adc;
    } uopcode_arithmetic_t;

    typedef struct packed {
        logic op_not;
        logic op_test;
        logic op_and;
        logic op_or;
        logic op_xor;
    } uopcode_logic_ops_t;

    typedef struct packed {
        logic op_mov;
        logic op_cmov;
        logic op_movbe;
        logic op_movsx;
        logic op_movzx;
        logic op_xchg;
    } uopcode_data_t;

    typedef struct packed {
        logic op_branch;
        logic op_call;
        logic op_ret;
    } uopcode_control_t;

    typedef struct packed {
        logic op_pop;
        logic op_push;
    } uopcode_stack_t;

    typedef struct packed {
        logic op_string;
    } uopcode_string_ops_t;

    typedef struct packed {
        logic op_misc;
        logic op_bound;
        logic op_flag_ctrl;
    } uopcode_system_ops_t;

    typedef struct packed {
        logic op_mmx;
    } uopcode_mmx_t;

    typedef struct packed {
        uopcode_arithmetic_t arithmetic;
        uopcode_logic_ops_t logic_ops;
        uopcode_data_t data;
        uopcode_control_t control;
        uopcode_stack_t stack_ops;
        uopcode_string_ops_t string_ops;
        uopcode_system_ops_t system_ops;
        uopcode_mmx_t mmx;
    } uopcode_flags_t;
endpackage
