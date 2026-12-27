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
//  File        : exu_system_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Dispatch system operations and select their effects
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_system_dispatch (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                    [31: 0] i_desc_lar_result,
    input  logic                    [31: 0] i_desc_lsl_result,
    input  logic                            i_desc_match,
    input  logic                            i_desc_verr_ok,
    input  logic                            i_desc_verw_ok,
    input  logic                    [2: 0]  i_dest_reg,
    input  logic                    [31: 0] i_displacement,
    input  logic                            i_enter_active_r,
    input  logic                            i_far_call_pending_r,
    input  logic                    [31: 0] i_far_ret_disp_adjust,
    input  logic                            i_far_ret_real,
    input  logic                            i_fast_seg_allowed,
    input  logic                            i_fx_restore,
    input  logic                            i_has_disp,
    input  logic                    [31: 0] i_cr0_data,
    input  logic                    [31: 0] i_cr2_data,
    input  logic                    [31: 0] i_cr3_data,
    input  logic                    [31: 0] i_cr4_data,
    input  logic                    [31: 0] i_eip,
    input  logic                    [31: 0] i_gdtr_base,
    input  logic                    [15: 0] i_gdtr_limit,
    input  logic                    [31: 0] i_gpr_eax,
    input  logic                    [31: 0] i_gpr_ebp,
    input  logic                    [31: 0] i_gpr_ebx,
    input  logic                    [31: 0] i_gpr_esp,
    input  logic                    [31: 0] i_idtr_base,
    input  logic                    [15: 0] i_idtr_limit,
    input  logic                            i_of,
    input  logic                            i_zf,
    input  logic                    [31: 0] i_immediate,
    input  logic                    [15: 0] i_ldt_selector_r,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_access,
    input  logic                            i_mem_op_complete_eff,
    input  logic                            i_mem_size_is_word,
    input  logic                            i_misc_load_pending_r,
    input  logic                            i_msr_access_fault,
    input  logic                    [31: 0] i_msr_eax,
    input  logic                    [31: 0] i_msr_sysenter_eip,
    input  logic                    [31: 0] i_msr_sysenter_esp,
    input  logic                    [63: 0] i_pmc_data,
    input  logic                            i_rdpmc_access_fault,
    input  logic                            i_rdtsc_access_fault,
    input  logic                    [31: 0] i_src1_data,
    input  logic                    [31: 0] i_src2_data,
    input  logic                    [31: 0] i_system_exec_i_dr_read_data,
    input  logic                    [2: 0]  i_system_exec_i_eee,
    input  logic                    [31: 0] i_system_exec_i_fx_save_word,
    input  logic                    [31: 0] i_system_exec_i_segment_word,
    input  logic                    [31: 0] i_system_exec_i_testreg_read_data,
    input  logic                    [15: 0] i_tr_selector_r,
    input  logic                    [63: 0] i_tsc_value,
    output exu_misc_system_effect_t         o_misc_system_effect
);

    // Misc system dispatch
    exu_misc_system_effect_t system_exec_effect_invd;
    exu_misc_system_effect_t system_exec_effect_wbinvd;
    exu_misc_system_effect_t system_exec_effect_invlpg;
    exu_misc_system_effect_t system_exec_effect_lgdt;
    exu_misc_system_effect_t system_exec_effect_lidt;
    exu_misc_system_effect_t system_exec_effect_sgdt;
    exu_misc_system_effect_t system_exec_effect_sidt;
    exu_misc_system_effect_t system_exec_effect_lmsw;
    exu_misc_system_effect_t system_exec_effect_clts;
    exu_misc_system_effect_t system_exec_effect_smsw;
    exu_misc_system_effect_t system_exec_effect_leave;
    exu_misc_system_effect_t system_exec_effect_mov_cr;
    exu_misc_system_effect_t system_exec_effect_mov_from_cr;
    exu_misc_system_effect_t system_exec_effect_in;
    exu_misc_system_effect_t system_exec_effect_out;
    exu_misc_system_effect_t system_exec_effect_int;
    exu_misc_system_effect_t system_exec_effect_iret;
    exu_misc_system_effect_t system_exec_effect_mov_seg;
    exu_misc_system_effect_t system_exec_effect_store_seg;
    exu_misc_system_effect_t system_exec_effect_push_seg;
    exu_misc_system_effect_t system_exec_effect_pop_seg;
    exu_misc_system_effect_t system_exec_effect_xlat;
    exu_misc_system_effect_t system_exec_effect_enter;
    exu_misc_system_effect_t system_exec_effect_far_jmp;
    exu_misc_system_effect_t system_exec_effect_far_call;
    exu_misc_system_effect_t system_exec_effect_far_ret;
    exu_misc_system_effect_t system_exec_effect_lds;
    exu_misc_system_effect_t system_exec_effect_les;
    exu_misc_system_effect_t system_exec_effect_lfs;
    exu_misc_system_effect_t system_exec_effect_lgs;
    exu_misc_system_effect_t system_exec_effect_lss;
    exu_misc_system_effect_t system_exec_effect_lldt;
    exu_misc_system_effect_t system_exec_effect_ltr;
    exu_misc_system_effect_t system_exec_effect_arpl;
    exu_misc_system_effect_t system_exec_effect_verr;
    exu_misc_system_effect_t system_exec_effect_verw;
    exu_misc_system_effect_t system_exec_effect_lar;
    exu_misc_system_effect_t system_exec_effect_lsl;
    exu_misc_system_effect_t system_exec_effect_bound;
    exu_misc_system_effect_t system_exec_effect_rdtsc;
    exu_misc_system_effect_t system_exec_effect_rdmsr;
    exu_misc_system_effect_t system_exec_effect_wrmsr;
    exu_misc_system_effect_t system_exec_effect_rdpmc;
    exu_misc_system_effect_t system_exec_effect_sldt;
    exu_misc_system_effect_t system_exec_effect_str;
    exu_misc_system_effect_t system_exec_effect_mov_dr;
    exu_misc_system_effect_t system_exec_effect_mov_from_dr;
    exu_misc_system_effect_t system_exec_effect_mov_tr;
    exu_misc_system_effect_t system_exec_effect_mov_from_tr;
    exu_misc_system_effect_t system_exec_effect_sysenter;
    exu_misc_system_effect_t system_exec_effect_sysexit;
    exu_misc_system_effect_t system_exec_effect_fxsave;
    exu_misc_system_effect_t system_exec_effect_fxrstor;
    exu_misc_system_effect_t system_exec_effect_ud;

    exu_sys_invd u_system_exec_invd (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_invd)
    );
    exu_sys_wbinvd u_system_exec_wbinvd (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_wbinvd)
    );
    exu_sys_invlpg u_system_exec_invlpg (
        .i_agu_addr (i_agu_addr),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_invlpg)
    );
    exu_sys_lgdt u_system_exec_lgdt (
        .i_agu_addr            (i_agu_addr),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lgdt)
    );
    exu_sys_lidt u_system_exec_lidt (
        .i_agu_addr            (i_agu_addr),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lidt)
    );
    exu_sys_sgdt u_system_exec_sgdt (
        .i_agu_addr   (i_agu_addr),
        .i_gdtr_base  (i_gdtr_base),
        .i_gdtr_limit (i_gdtr_limit),
        .i_zf         (i_zf),
        .o_effect     (system_exec_effect_sgdt)
    );
    exu_sys_sidt u_system_exec_sidt (
        .i_agu_addr   (i_agu_addr),
        .i_idtr_base  (i_idtr_base),
        .i_idtr_limit (i_idtr_limit),
        .i_zf         (i_zf),
        .o_effect     (system_exec_effect_sidt)
    );
    exu_sys_lmsw u_system_exec_lmsw (
        .i_cr0_data  (i_cr0_data),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_lmsw)
    );
    exu_sys_clts u_system_exec_clts (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_clts)
    );
    exu_sys_smsw u_system_exec_smsw (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_smsw)
    );
    exu_sys_leave u_system_exec_leave (
        .i_gpr_ebp             (i_gpr_ebp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_leave)
    );
    exu_sys_mov_cr u_system_exec_mov_cr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_cr)
    );
    exu_sys_mov_from_cr u_system_exec_mov_from_cr (
        .i_cr0_data (i_cr0_data),
        .i_cr2_data (i_cr2_data),
        .i_cr3_data (i_cr3_data),
        .i_cr4_data (i_cr4_data),
        .i_eee      (i_system_exec_i_eee),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_mov_from_cr)
    );
    exu_sys_in u_system_exec_in (
        .i_immediate           (i_immediate),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_src1_data           (i_src1_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_in)
    );
    exu_sys_out u_system_exec_out (
        .i_immediate           (i_immediate),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_src1_data           (i_src1_data),
        .i_src2_data           (i_src2_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_out)
    );
    exu_sys_int u_system_exec_int (
        .i_displacement (i_displacement),
        .i_has_disp     (i_has_disp),
        .i_eip          (i_eip),
        .i_of           (i_of),
        .i_immediate    (i_immediate),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_int)
    );
    exu_sys_iret u_system_exec_iret (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_iret)
    );
    exu_sys_mov_seg u_system_exec_mov_seg (
        .i_agu_addr            (i_agu_addr),
        .i_immediate           (i_immediate),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_src2_data           (i_src2_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_mov_seg)
    );
    exu_sys_store_seg u_system_exec_store_seg (
        .i_agu_addr            (i_agu_addr),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_access          (i_mem_access),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_segment_word        (i_system_exec_i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_store_seg)
    );
    exu_sys_push_seg u_system_exec_push_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_segment_word        (i_system_exec_i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_push_seg)
    );
    exu_sys_pop_seg u_system_exec_pop_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_pop_seg)
    );
    exu_sys_xlat u_system_exec_xlat (
        .i_gpr_eax             (i_gpr_eax),
        .i_gpr_ebx             (i_gpr_ebx),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_xlat)
    );
    exu_sys_enter u_system_exec_enter (
        .i_enter_active_r      (i_enter_active_r),
        .i_gpr_ebp             (i_gpr_ebp),
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_mem_size_is_word    (i_mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_enter)
    );
    exu_sys_far_jmp u_system_exec_far_jmp (
        .i_agu_addr            (i_agu_addr),
        .i_displacement        (i_displacement),
        .i_cr0_data            (i_cr0_data),
        .i_immediate           (i_immediate),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_jmp)
    );
    exu_sys_far_call u_system_exec_far_call (
        .i_agu_addr            (i_agu_addr),
        .i_far_call_pending_r  (i_far_call_pending_r),
        .i_mem_access          (i_mem_access),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_call)
    );
    exu_sys_far_ret u_system_exec_far_ret (
        .i_far_ret_disp_adjust (i_far_ret_disp_adjust),
        .i_far_ret_real        (i_far_ret_real),
        .i_gpr_esp             (i_gpr_esp),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_ret)
    );
    exu_sys_lds u_system_exec_lds (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lds)
    );
    exu_sys_les u_system_exec_les (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_les)
    );
    exu_sys_lfs u_system_exec_lfs (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lfs)
    );
    exu_sys_lgs u_system_exec_lgs (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lgs)
    );
    exu_sys_lss u_system_exec_lss (
        .i_agu_addr            (i_agu_addr),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lss)
    );
    exu_sys_lldt u_system_exec_lldt (
        .i_src1_data (i_src1_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_lldt)
    );
    exu_sys_ltr u_system_exec_ltr (
        .i_src1_data (i_src1_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_ltr)
    );
    exu_sys_arpl u_system_exec_arpl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_arpl)
    );
    exu_sys_verr u_system_exec_verr (
        .i_desc_verr_ok (i_desc_verr_ok),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_verr)
    );
    exu_sys_verw u_system_exec_verw (
        .i_desc_verw_ok (i_desc_verw_ok),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_verw)
    );
    exu_sys_lar u_system_exec_lar (
        .i_desc_lar_result (i_desc_lar_result),
        .i_desc_match      (i_desc_match),
        .i_zf              (i_zf),
        .o_effect          (system_exec_effect_lar)
    );
    exu_sys_lsl u_system_exec_lsl (
        .i_desc_lsl_result (i_desc_lsl_result),
        .i_desc_match      (i_desc_match),
        .i_zf              (i_zf),
        .o_effect          (system_exec_effect_lsl)
    );
    exu_sys_bound u_system_exec_bound (
        .i_agu_addr            (i_agu_addr),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_bound)
    );
    exu_sys_rdtsc u_system_exec_rdtsc (
        .i_rdtsc_access_fault (i_rdtsc_access_fault),
        .i_tsc_value          (i_tsc_value),
        .i_zf                 (i_zf),
        .o_effect             (system_exec_effect_rdtsc)
    );
    exu_sys_rdmsr u_system_exec_rdmsr (
        .i_msr_access_fault (i_msr_access_fault),
        .i_msr_eax          (i_msr_eax),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_rdmsr)
    );
    exu_sys_wrmsr u_system_exec_wrmsr (
        .i_msr_access_fault (i_msr_access_fault),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_wrmsr)
    );
    exu_sys_rdpmc u_system_exec_rdpmc (
        .i_pmc_data           (i_pmc_data),
        .i_rdpmc_access_fault (i_rdpmc_access_fault),
        .i_zf                 (i_zf),
        .o_effect             (system_exec_effect_rdpmc)
    );
    exu_sys_sldt u_system_exec_sldt (
        .i_ldt_selector_r (i_ldt_selector_r),
        .i_zf             (i_zf),
        .o_effect         (system_exec_effect_sldt)
    );
    exu_sys_str u_system_exec_str (
        .i_tr_selector_r (i_tr_selector_r),
        .i_zf            (i_zf),
        .o_effect        (system_exec_effect_str)
    );
    exu_sys_mov_dr u_system_exec_mov_dr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_dr)
    );
    exu_sys_mov_from_dr u_system_exec_mov_from_dr (
        .i_dr_read_data (i_system_exec_i_dr_read_data),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_mov_from_dr)
    );
    exu_sys_mov_tr u_system_exec_mov_tr (
        .i_dest_reg  (i_dest_reg),
        .i_src2_data (i_src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_tr)
    );
    exu_sys_mov_from_tr u_system_exec_mov_from_tr (
        .i_testreg_read_data (i_system_exec_i_testreg_read_data),
        .i_zf                (i_zf),
        .o_effect            (system_exec_effect_mov_from_tr)
    );
    exu_sys_sysenter u_system_exec_sysenter (
        .i_fast_seg_allowed (i_fast_seg_allowed),
        .i_msr_sysenter_eip (i_msr_sysenter_eip),
        .i_msr_sysenter_esp (i_msr_sysenter_esp),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_sysenter)
    );
    exu_sys_sysexit u_system_exec_sysexit (
        .i_fast_seg_allowed (i_fast_seg_allowed),
        .i_src1_data        (i_src1_data),
        .i_src2_data        (i_src2_data),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_sysexit)
    );
    exu_sys_fxsave u_system_exec_fxsave (
        .i_agu_addr            (i_agu_addr),
        .i_fx_restore          (i_fx_restore),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_fx_save_word        (i_system_exec_i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_fxsave)
    );
    exu_sys_fxrstor u_system_exec_fxrstor (
        .i_agu_addr            (i_agu_addr),
        .i_fx_restore          (i_fx_restore),
        .i_load_pending_r      (i_load_pending_r),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_fx_save_word        (i_system_exec_i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_fxrstor)
    );
    exu_sys_ud u_system_exec_ud (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_ud)
    );

    always_comb begin
        o_misc_system_effect        = '0;
        o_misc_system_effect.new_zf = i_zf;
        case (i_immediate[7: 0])
            `MISC_SUB_INVD: o_misc_system_effect = system_exec_effect_invd;
            `MISC_SUB_WBINVD: o_misc_system_effect = system_exec_effect_wbinvd;
            `MISC_SUB_INVLPG: o_misc_system_effect = system_exec_effect_invlpg;
            `MISC_SUB_LGDT: o_misc_system_effect = system_exec_effect_lgdt;
            `MISC_SUB_LIDT: o_misc_system_effect = system_exec_effect_lidt;
            `MISC_SUB_SGDT: o_misc_system_effect = system_exec_effect_sgdt;
            `MISC_SUB_SIDT: o_misc_system_effect = system_exec_effect_sidt;
            `MISC_SUB_LMSW: o_misc_system_effect = system_exec_effect_lmsw;
            `MISC_SUB_CLTS: o_misc_system_effect = system_exec_effect_clts;
            `MISC_SUB_SMSW: o_misc_system_effect = system_exec_effect_smsw;
            `MISC_SUB_LEAVE: o_misc_system_effect = system_exec_effect_leave;
            `MISC_SUB_MOV_CR: o_misc_system_effect = system_exec_effect_mov_cr;
            `MISC_SUB_MOV_FROM_CR: o_misc_system_effect = system_exec_effect_mov_from_cr;
            `MISC_SUB_IN: o_misc_system_effect = system_exec_effect_in;
            `MISC_SUB_OUT: o_misc_system_effect = system_exec_effect_out;
            `MISC_SUB_INT: o_misc_system_effect = system_exec_effect_int;
            `MISC_SUB_IRET: o_misc_system_effect = system_exec_effect_iret;
            `MISC_SUB_MOV_SEG: o_misc_system_effect = system_exec_effect_mov_seg;
            `MISC_SUB_STORE_SEG: o_misc_system_effect = system_exec_effect_store_seg;
            `MISC_SUB_PUSH_SEG: o_misc_system_effect = system_exec_effect_push_seg;
            `MISC_SUB_POP_SEG: o_misc_system_effect = system_exec_effect_pop_seg;
            `MISC_SUB_XLAT: o_misc_system_effect = system_exec_effect_xlat;
            `MISC_SUB_ENTER: o_misc_system_effect = system_exec_effect_enter;
            `MISC_SUB_FAR_JMP: o_misc_system_effect = system_exec_effect_far_jmp;
            `MISC_SUB_FAR_CALL: o_misc_system_effect = system_exec_effect_far_call;
            `MISC_SUB_FAR_RET: o_misc_system_effect = system_exec_effect_far_ret;
            `MISC_SUB_LDS: o_misc_system_effect = system_exec_effect_lds;
            `MISC_SUB_LES: o_misc_system_effect = system_exec_effect_les;
            `MISC_SUB_LFS: o_misc_system_effect = system_exec_effect_lfs;
            `MISC_SUB_LGS: o_misc_system_effect = system_exec_effect_lgs;
            `MISC_SUB_LSS: o_misc_system_effect = system_exec_effect_lss;
            `MISC_SUB_LLDT: o_misc_system_effect = system_exec_effect_lldt;
            `MISC_SUB_LTR: o_misc_system_effect = system_exec_effect_ltr;
            `MISC_SUB_ARPL: o_misc_system_effect = system_exec_effect_arpl;
            `MISC_SUB_VERR: o_misc_system_effect = system_exec_effect_verr;
            `MISC_SUB_VERW: o_misc_system_effect = system_exec_effect_verw;
            `MISC_SUB_LAR: o_misc_system_effect = system_exec_effect_lar;
            `MISC_SUB_LSL: o_misc_system_effect = system_exec_effect_lsl;
            `MISC_SUB_BOUND: o_misc_system_effect = system_exec_effect_bound;
            `MISC_SUB_RDTSC: o_misc_system_effect = system_exec_effect_rdtsc;
            `MISC_SUB_RDMSR: o_misc_system_effect = system_exec_effect_rdmsr;
            `MISC_SUB_WRMSR: o_misc_system_effect = system_exec_effect_wrmsr;
            `MISC_SUB_RDPMC: o_misc_system_effect = system_exec_effect_rdpmc;
            `MISC_SUB_SLDT: o_misc_system_effect = system_exec_effect_sldt;
            `MISC_SUB_STR: o_misc_system_effect = system_exec_effect_str;
            `MISC_SUB_MOV_DR: o_misc_system_effect = system_exec_effect_mov_dr;
            `MISC_SUB_MOV_FROM_DR: o_misc_system_effect = system_exec_effect_mov_from_dr;
            `MISC_SUB_MOV_TR: o_misc_system_effect = system_exec_effect_mov_tr;
            `MISC_SUB_MOV_FROM_TR: o_misc_system_effect = system_exec_effect_mov_from_tr;
            `MISC_SUB_SYSENTER: o_misc_system_effect = system_exec_effect_sysenter;
            `MISC_SUB_SYSEXIT: o_misc_system_effect = system_exec_effect_sysexit;
            `MISC_SUB_FXSAVE: o_misc_system_effect = system_exec_effect_fxsave;
            `MISC_SUB_FXRSTOR: o_misc_system_effect = system_exec_effect_fxrstor;
            `MISC_SUB_UD: o_misc_system_effect = system_exec_effect_ud;
            default: ;
        endcase
    end

endmodule
