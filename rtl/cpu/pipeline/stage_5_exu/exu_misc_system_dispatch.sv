// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_misc_system_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Dispatch system micro-operation effects
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_misc_system_dispatch (
    input  logic                    [31: 0]  i_agu_addr,
    input  logic                    [ 31: 0] i_desc_lar_result,
    input  logic                    [ 31: 0] i_desc_lsl_result,
    input  logic                             i_desc_match,
    input  logic                             i_desc_verr_ok,
    input  logic                             i_desc_verw_ok,
    input  logic                    [ 2: 0]  i_dest_reg,
    input  logic                    [31: 0]  i_displacement,
    input  logic                             i_enter_active_r,
    input  logic                             i_far_call_pending_r,
    input  logic                    [31: 0]  i_far_ret_disp_adjust,
    input  logic                             i_far_ret_real,
    input  logic                             i_fast_seg_allowed,
    input  logic                             i_fx_restore,
    input  logic                             i_has_disp,
    input  logic                    [31: 0]  i_cr0_data,
    input  logic                    [31: 0]  i_cr2_data,
    input  logic                    [31: 0]  i_cr3_data,
    input  logic                    [31: 0]  i_cr4_data,
    input  logic                    [31: 0]  i_eip,
    input  logic                    [31: 0]  i_gdtr_base,
    input  logic                    [15: 0]  i_gdtr_limit,
    input  logic                    [31: 0]  i_gpr_eax,
    input  logic                    [31: 0]  i_gpr_ebp,
    input  logic                    [31: 0]  i_gpr_ebx,
    input  logic                    [31: 0]  i_gpr_esp,
    input  logic                    [31: 0]  i_idtr_base,
    input  logic                    [15: 0]  i_idtr_limit,
    input  logic                             i_of,
    input  logic                    [31: 0]  i_immediate,
    input  logic                    [ 15: 0] i_ldt_selector_r,
    input  logic                             i_load_pending_r,
    input  logic                             i_mem_access,
    input  logic                             i_mem_op_complete_eff,
    input  logic                             i_mem_size_is_word,
    input  logic                             i_misc_load_pending_r,
    input  logic                             i_msr_access_fault,
    input  logic                    [ 31: 0] i_msr_eax,
    input  logic                    [ 31: 0] i_msr_sysenter_eip,
    input  logic                    [ 31: 0] i_msr_sysenter_esp,
    input  logic                    [63: 0]  i_pmc_data,
    input  logic                             i_rdpmc_access_fault,
    input  logic                             i_rdtsc_access_fault,
    input  logic                    [31: 0]  i_src1_data,
    input  logic                    [31: 0]  i_src2_data,
    input  logic                    [ 15: 0] i_tr_selector_r,
    input  logic                    [ 63: 0] i_tsc_value,
    input  logic                    [31: 0]  i_segment_word,
    input  logic                    [31: 0]  i_dr_read_data,
    input  logic                    [31: 0]  i_testreg_read_data,
    input  logic                    [ 2: 0]  i_eee,
    input  logic                    [31: 0]  i_fx_save_word,
    input  logic                             i_zf,
    output exu_misc_system_effect_t          o_effect
);

    exu_misc_system_effect_t effect_invd;
    exu_misc_system_effect_t effect_wbinvd;
    exu_misc_system_effect_t effect_invlpg;
    exu_misc_system_effect_t effect_lgdt;
    exu_misc_system_effect_t effect_lidt;
    exu_misc_system_effect_t effect_sgdt;
    exu_misc_system_effect_t effect_sidt;
    exu_misc_system_effect_t effect_lmsw;
    exu_misc_system_effect_t effect_clts;
    exu_misc_system_effect_t effect_smsw;
    exu_misc_system_effect_t effect_leave;
    exu_misc_system_effect_t effect_mov_cr;
    exu_misc_system_effect_t effect_mov_from_cr;
    exu_misc_system_effect_t effect_in;
    exu_misc_system_effect_t effect_out;
    exu_misc_system_effect_t effect_int;
    exu_misc_system_effect_t effect_iret;
    exu_misc_system_effect_t effect_mov_seg;
    exu_misc_system_effect_t effect_store_seg;
    exu_misc_system_effect_t effect_push_seg;
    exu_misc_system_effect_t effect_pop_seg;
    exu_misc_system_effect_t effect_xlat;
    exu_misc_system_effect_t effect_enter;
    exu_misc_system_effect_t effect_far_jmp;
    exu_misc_system_effect_t effect_far_call;
    exu_misc_system_effect_t effect_far_ret;
    exu_misc_system_effect_t effect_lds;
    exu_misc_system_effect_t effect_les;
    exu_misc_system_effect_t effect_lfs;
    exu_misc_system_effect_t effect_lgs;
    exu_misc_system_effect_t effect_lss;
    exu_misc_system_effect_t effect_lldt;
    exu_misc_system_effect_t effect_ltr;
    exu_misc_system_effect_t effect_arpl;
    exu_misc_system_effect_t effect_verr;
    exu_misc_system_effect_t effect_verw;
    exu_misc_system_effect_t effect_lar;
    exu_misc_system_effect_t effect_lsl;
    exu_misc_system_effect_t effect_bound;
    exu_misc_system_effect_t effect_rdtsc;
    exu_misc_system_effect_t effect_rdmsr;
    exu_misc_system_effect_t effect_wrmsr;
    exu_misc_system_effect_t effect_rdpmc;
    exu_misc_system_effect_t effect_sldt;
    exu_misc_system_effect_t effect_str;
    exu_misc_system_effect_t effect_mov_dr;
    exu_misc_system_effect_t effect_mov_from_dr;
    exu_misc_system_effect_t effect_mov_tr;
    exu_misc_system_effect_t effect_mov_from_tr;
    exu_misc_system_effect_t effect_sysenter;
    exu_misc_system_effect_t effect_sysexit;
    exu_misc_system_effect_t effect_fxsave;
    exu_misc_system_effect_t effect_fxrstor;
    exu_misc_system_effect_t effect_ud;

    exu_sys_invd u_invd (
        .i_zf     (i_zf),
        .o_effect (effect_invd)
    );
    exu_sys_wbinvd u_wbinvd (
        .i_zf     (i_zf),
        .o_effect (effect_wbinvd)
    );
    exu_sys_invlpg u_invlpg (
        .i_agu_addr (i_agu_addr),
        .i_zf       (i_zf),
        .o_effect   (effect_invlpg)
    );
    exu_sys_lgdt u_lgdt (
        .i_agu_addr            (i_agu_addr),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lgdt)
    );
    exu_sys_lidt u_lidt (
        .i_agu_addr            (i_agu_addr),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lidt)
    );
    exu_sys_sgdt u_sgdt (
        .i_agu_addr   (i_agu_addr),
        .i_gdtr_base  (i_gdtr_base),
        .i_gdtr_limit (i_gdtr_limit),
        .i_zf         (i_zf),
        .o_effect     (effect_sgdt)
    );
    exu_sys_sidt u_sidt (
        .i_agu_addr   (i_agu_addr),
        .i_idtr_base  (i_idtr_base),
        .i_idtr_limit (i_idtr_limit),
        .i_zf         (i_zf),
        .o_effect     (effect_sidt)
    );
    exu_sys_lmsw u_lmsw (
        .i_cr0_data  (i_cr0_data),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (effect_lmsw)
    );
    exu_sys_clts u_clts (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (effect_clts)
    );
    exu_sys_smsw u_smsw (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (effect_smsw)
    );
    exu_sys_leave u_leave (
        .i_gpr_ebp             (i_gpr_ebp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_leave)
    );
    exu_sys_mov_cr u_mov_cr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (effect_mov_cr)
    );
    exu_sys_mov_from_cr u_mov_from_cr (
        .i_cr0_data (i_cr0_data),
        .i_cr2_data (i_cr2_data),
        .i_cr3_data (i_cr3_data),
        .i_cr4_data (i_cr4_data),
        .i_eee      (i_eee),
        .i_zf       (i_zf),
        .o_effect   (effect_mov_from_cr)
    );
    exu_sys_in u_in (
        .i_immediate           (i_immediate),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_src1_data           (i_src1_data),
        .i_zf                  (i_zf),
        .o_effect              (effect_in)
    );
    exu_sys_out u_out (
        .i_immediate           (i_immediate),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_src1_data           (i_src1_data),
        .i_src2_data           (i_src2_data),
        .i_zf                  (i_zf),
        .o_effect              (effect_out)
    );
    exu_sys_int u_int (
        .i_displacement (i_displacement),
        .i_has_disp     (i_has_disp),
        .i_eip          (i_eip),
        .i_of           (i_of),
        .i_immediate    (i_immediate),
        .i_zf           (i_zf),
        .o_effect       (effect_int)
    );
    exu_sys_iret u_iret (
        .i_zf     (i_zf),
        .o_effect (effect_iret)
    );
    exu_sys_mov_seg u_mov_seg (
        .i_agu_addr            (i_agu_addr),
        .i_immediate           (i_immediate),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_src2_data           (i_src2_data),
        .i_zf                  (i_zf),
        .o_effect              (effect_mov_seg)
    );
    exu_sys_store_seg u_store_seg (
        .i_agu_addr            (i_agu_addr),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_access          (i_mem_access),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_segment_word        (i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_store_seg)
    );
    exu_sys_push_seg u_push_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_segment_word        (i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_push_seg)
    );
    exu_sys_pop_seg u_pop_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (effect_pop_seg)
    );
    exu_sys_xlat u_xlat (
        .i_gpr_eax             (i_gpr_eax),
        .i_gpr_ebx             (i_gpr_ebx),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (effect_xlat)
    );
    exu_sys_enter u_enter (
        .i_enter_active_r      (i_enter_active_r),
        .i_gpr_ebp             (i_gpr_ebp),
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_enter)
    );
    exu_sys_far_jmp u_far_jmp (
        .i_agu_addr            (i_agu_addr),
        .i_displacement        (i_displacement),
        .i_cr0_data            (i_cr0_data),
        .i_immediate           (i_immediate),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_far_jmp)
    );
    exu_sys_far_call u_far_call (
        .i_agu_addr            (i_agu_addr),
        .i_far_call_pending_r  (i_far_call_pending_r),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_far_call)
    );
    exu_sys_far_ret u_far_ret (
        .i_far_ret_disp_adjust (i_far_ret_disp_adjust),
        .i_far_ret_real        (i_far_ret_real),
        .i_gpr_esp             (i_gpr_esp),
        .i_zf                  (i_zf),
        .o_effect              (effect_far_ret)
    );
    exu_sys_lds u_lds (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lds)
    );
    exu_sys_les u_les (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_les)
    );
    exu_sys_lfs u_lfs (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lfs)
    );
    exu_sys_lgs u_lgs (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lgs)
    );
    exu_sys_lss u_lss (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (effect_lss)
    );
    exu_sys_lldt u_lldt (
        .i_src1_data (i_src1_data),
        .i_zf        (i_zf),
        .o_effect    (effect_lldt)
    );
    exu_sys_ltr u_ltr (
        .i_src1_data (i_src1_data),
        .i_zf        (i_zf),
        .o_effect    (effect_ltr)
    );
    exu_sys_arpl u_arpl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (effect_arpl)
    );
    exu_sys_verr u_verr (
        .i_desc_verr_ok (i_desc_verr_ok),
        .i_zf           (i_zf),
        .o_effect       (effect_verr)
    );
    exu_sys_verw u_verw (
        .i_desc_verw_ok (i_desc_verw_ok),
        .i_zf           (i_zf),
        .o_effect       (effect_verw)
    );
    exu_sys_lar u_lar (
        .i_desc_lar_result (i_desc_lar_result),
        .i_desc_match      (i_desc_match),
        .i_zf              (i_zf),
        .o_effect          (effect_lar)
    );
    exu_sys_lsl u_lsl (
        .i_desc_lsl_result (i_desc_lsl_result),
        .i_desc_match      (i_desc_match),
        .i_zf              (i_zf),
        .o_effect          (effect_lsl)
    );
    exu_sys_bound u_bound (
        .i_agu_addr            (i_agu_addr),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (effect_bound)
    );
    exu_sys_rdtsc u_rdtsc (
        .i_rdtsc_access_fault (i_rdtsc_access_fault),
        .i_tsc_value          (i_tsc_value),
        .i_zf                 (i_zf),
        .o_effect             (effect_rdtsc)
    );
    exu_sys_rdmsr u_rdmsr (
        .i_msr_access_fault (i_msr_access_fault),
        .i_msr_eax          (i_msr_eax),
        .i_zf               (i_zf),
        .o_effect           (effect_rdmsr)
    );
    exu_sys_wrmsr u_wrmsr (
        .i_msr_access_fault (i_msr_access_fault),
        .i_zf               (i_zf),
        .o_effect           (effect_wrmsr)
    );
    exu_sys_rdpmc u_rdpmc (
        .i_pmc_data           (i_pmc_data),
        .i_rdpmc_access_fault (i_rdpmc_access_fault),
        .i_zf                 (i_zf),
        .o_effect             (effect_rdpmc)
    );
    exu_sys_sldt u_sldt (
        .i_ldt_selector_r (i_ldt_selector_r),
        .i_zf             (i_zf),
        .o_effect         (effect_sldt)
    );
    exu_sys_str u_str (
        .i_tr_selector_r (i_tr_selector_r),
        .i_zf            (i_zf),
        .o_effect        (effect_str)
    );
    exu_sys_mov_dr u_mov_dr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (effect_mov_dr)
    );
    exu_sys_mov_from_dr u_mov_from_dr (
        .i_dr_read_data (i_dr_read_data),
        .i_zf           (i_zf),
        .o_effect       (effect_mov_from_dr)
    );
    exu_sys_mov_tr u_mov_tr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (effect_mov_tr)
    );
    exu_sys_mov_from_tr u_mov_from_tr (
        .i_testreg_read_data (i_testreg_read_data),
        .i_zf                (i_zf),
        .o_effect            (effect_mov_from_tr)
    );
    exu_sys_sysenter u_sysenter (
        .i_fast_seg_allowed (i_fast_seg_allowed),
        .i_msr_sysenter_eip (i_msr_sysenter_eip),
        .i_msr_sysenter_esp (i_msr_sysenter_esp),
        .i_zf               (i_zf),
        .o_effect           (effect_sysenter)
    );
    exu_sys_sysexit u_sysexit (
        .i_fast_seg_allowed (i_fast_seg_allowed),
        .i_src1_data        (i_src1_data),
        .i_src2_data        (i_src2_data),
        .i_zf               (i_zf),
        .o_effect           (effect_sysexit)
    );
    exu_sys_fxsave u_fxsave (
        .i_agu_addr            (i_agu_addr),
        .i_fx_restore          (i_fx_restore),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_fx_save_word        (i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_fxsave)
    );
    exu_sys_fxrstor u_fxrstor (
        .i_agu_addr            (i_agu_addr),
        .i_fx_restore          (i_fx_restore),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_fx_save_word        (i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (effect_fxrstor)
    );
    exu_sys_ud u_ud (
        .i_zf     (i_zf),
        .o_effect (effect_ud)
    );

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        case (i_immediate[7: 0])
            `MISC_SUB_INVD: o_effect = effect_invd;
            `MISC_SUB_WBINVD: o_effect = effect_wbinvd;
            `MISC_SUB_INVLPG: o_effect = effect_invlpg;
            `MISC_SUB_LGDT: o_effect = effect_lgdt;
            `MISC_SUB_LIDT: o_effect = effect_lidt;
            `MISC_SUB_SGDT: o_effect = effect_sgdt;
            `MISC_SUB_SIDT: o_effect = effect_sidt;
            `MISC_SUB_LMSW: o_effect = effect_lmsw;
            `MISC_SUB_CLTS: o_effect = effect_clts;
            `MISC_SUB_SMSW: o_effect = effect_smsw;
            `MISC_SUB_LEAVE: o_effect = effect_leave;
            `MISC_SUB_MOV_CR: o_effect = effect_mov_cr;
            `MISC_SUB_MOV_FROM_CR: o_effect = effect_mov_from_cr;
            `MISC_SUB_IN: o_effect = effect_in;
            `MISC_SUB_OUT: o_effect = effect_out;
            `MISC_SUB_INT: o_effect = effect_int;
            `MISC_SUB_IRET: o_effect = effect_iret;
            `MISC_SUB_MOV_SEG: o_effect = effect_mov_seg;
            `MISC_SUB_STORE_SEG: o_effect = effect_store_seg;
            `MISC_SUB_PUSH_SEG: o_effect = effect_push_seg;
            `MISC_SUB_POP_SEG: o_effect = effect_pop_seg;
            `MISC_SUB_XLAT: o_effect = effect_xlat;
            `MISC_SUB_ENTER: o_effect = effect_enter;
            `MISC_SUB_FAR_JMP: o_effect = effect_far_jmp;
            `MISC_SUB_FAR_CALL: o_effect = effect_far_call;
            `MISC_SUB_FAR_RET: o_effect = effect_far_ret;
            `MISC_SUB_LDS: o_effect = effect_lds;
            `MISC_SUB_LES: o_effect = effect_les;
            `MISC_SUB_LFS: o_effect = effect_lfs;
            `MISC_SUB_LGS: o_effect = effect_lgs;
            `MISC_SUB_LSS: o_effect = effect_lss;
            `MISC_SUB_LLDT: o_effect = effect_lldt;
            `MISC_SUB_LTR: o_effect = effect_ltr;
            `MISC_SUB_ARPL: o_effect = effect_arpl;
            `MISC_SUB_VERR: o_effect = effect_verr;
            `MISC_SUB_VERW: o_effect = effect_verw;
            `MISC_SUB_LAR: o_effect = effect_lar;
            `MISC_SUB_LSL: o_effect = effect_lsl;
            `MISC_SUB_BOUND: o_effect = effect_bound;
            `MISC_SUB_RDTSC: o_effect = effect_rdtsc;
            `MISC_SUB_RDMSR: o_effect = effect_rdmsr;
            `MISC_SUB_WRMSR: o_effect = effect_wrmsr;
            `MISC_SUB_RDPMC: o_effect = effect_rdpmc;
            `MISC_SUB_SLDT: o_effect = effect_sldt;
            `MISC_SUB_STR: o_effect = effect_str;
            `MISC_SUB_MOV_DR: o_effect = effect_mov_dr;
            `MISC_SUB_MOV_FROM_DR: o_effect = effect_mov_from_dr;
            `MISC_SUB_MOV_TR: o_effect = effect_mov_tr;
            `MISC_SUB_MOV_FROM_TR: o_effect = effect_mov_from_tr;
            `MISC_SUB_SYSENTER: o_effect = effect_sysenter;
            `MISC_SUB_SYSEXIT: o_effect = effect_sysexit;
            `MISC_SUB_FXSAVE: o_effect = effect_fxsave;
            `MISC_SUB_FXRSTOR: o_effect = effect_fxrstor;
            `MISC_SUB_UD: o_effect = effect_ud;
            default: ;
        endcase
    end

endmodule
