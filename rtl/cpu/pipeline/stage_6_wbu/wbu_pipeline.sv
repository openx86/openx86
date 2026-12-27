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
//  File        : wbu_pipeline.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Merge execution, interrupt and segment writeback
// ============================================================================

`include "openx86_defs.h.sv"

module wbu_pipeline (
    input  logic        [31: 0]                i_eflags_if_cleared,
    input  logic                               i_eiu_clear_if,
    input  logic        [15: 0]                i_eiu_cs_selector,
    input  logic                               i_eiu_cs_valid,
    input  logic        [31: 0]                i_eiu_eflags_data,
    input  logic                               i_eiu_eflags_we,
    input  logic        [31: 0]                i_eiu_esp_data,
    input  logic                               i_eiu_esp_we,
    input  logic                               i_eiu_ip_valid,
    input  logic        [31: 0]                i_eiu_new_eip,
    input  logic        [31: 0]                i_exu_cr_data,
    input  logic        [ 2: 0]                i_exu_cr_index,
    input  logic                               i_exu_cr_we,
    input  logic        [31: 0]                i_exu_flags_data,
    input  logic                               i_exu_flags_enable,
    input  logic        [31: 0]                i_exu_gdtr_base,
    input  logic        [15: 0]                i_exu_gdtr_limit,
    input  logic                               i_exu_gdtr_we,
    input  logic        [31: 0]                i_exu_gpr_esp_data,
    input  logic                               i_exu_gpr_esp_we,
    input  logic        [31: 0]                i_exu_idtr_base,
    input  logic        [15: 0]                i_exu_idtr_limit,
    input  logic                               i_exu_idtr_we,
    input  logic        [31: 0]                i_exu_ip_data,
    input  logic                               i_exu_ip_enable,
    input  logic        [31: 0]                i_exu_mem_addr,
    input  logic                               i_exu_mem_valid,
    input  logic        [31: 0]                i_exu_mem_wdata,
    input  logic                               i_exu_mem_we,
    input  logic                               i_exu_seg_cs,
    input  logic        [63: 0]                i_exu_seg_descriptor,
    input  logic                               i_exu_seg_ds,
    input  logic                               i_exu_seg_es,
    input  logic                               i_exu_seg_fs,
    input  logic                               i_exu_seg_gs,
    input  logic        [15: 0]                i_exu_seg_selector,
    input  logic                               i_exu_seg_ss,
    input  logic                               i_exu_valid,
    input  logic                               i_fpu_exception_r,
    input  logic                               i_protected_mode,
    input  logic                               i_page_fault_event,
    input  logic        [31: 0]                i_pf_cr2_addr,
    input  logic                               i_slu_far_ret_esp_we,
    input  logic        [31: 0]                i_slu_far_ret_new_esp_r,
    input  logic        [31: 0]                i_slu_ip_write_data,
    input  logic                               i_slu_ip_write_enable,
    input  logic        [63: 0]                i_slu_seg_write_descriptor,
    input  logic                               i_slu_seg_write_enable,
    input  logic        [ 2: 0]                i_slu_seg_write_index,
    input  logic        [15: 0]                i_slu_seg_write_selector,
    output logic                               o_fpu_exception,
    output logic        [31: 0]                o_wrb_FLAGS_write_data,
    output logic                               o_wrb_FLAGS_write_enable,
    output logic        [31: 0]                o_wrb_IP_write_data,
    output logic                               o_wrb_IP_write_enable,
    output logic                               o_wrb_cr0_write_enable,
    output logic                               o_wrb_cr2_write_enable,
    output logic                               o_wrb_cr3_write_enable,
    output logic                               o_wrb_cr4_write_enable,
    output logic        [31: 0]                o_wrb_cr_write_data,
    output logic        [31: 0]                o_wrb_gdtr_write_base,
    output logic                               o_wrb_gdtr_write_enable,
    output logic        [15: 0]                o_wrb_gdtr_write_limit,
    output logic        [31: 0]                o_wrb_gpr_write_data_ESP,
    output logic                               o_wrb_gpr_write_enable_ESP,
    output logic        [31: 0]                o_wrb_idtr_write_base,
    output logic                               o_wrb_idtr_write_enable,
    output logic        [15: 0]                o_wrb_idtr_write_limit,
    output logic                               o_wrb_seg_cs_write_enable,
    output logic                               o_wrb_seg_ds_write_enable,
    output logic                               o_wrb_seg_es_write_enable,
    output logic                               o_wrb_seg_fs_write_enable,
    output logic                               o_wrb_seg_gs_write_enable,
    output logic                               o_wrb_seg_ss_write_enable,
    output logic        [63: 0]                o_wrb_seg_write_descriptor,
    output logic        [15: 0]                o_wrb_seg_write_selector,
    output logic        [31: 0]                o_wbu_ip_data,
    output logic                               o_wbu_ip_enable,
    input  logic                               clk,
    input  logic                               rst_n
);

    logic [63: 0]             eiu_cs_real_desc;
    logic                     eiu_cs_real_mode_valid;
    logic [63: 0]             slu_real_mode_desc;
    logic                     slu_seg_write_cs;
    logic                     slu_seg_write_ds;
    logic                     slu_seg_write_es;
    logic                     slu_seg_write_fs;
    logic                     slu_seg_write_gs;
    logic                     slu_seg_write_is_cs;
    logic                     slu_seg_write_ss;
    logic [31: 0]             wbu_cr_write_data;
    logic [15: 0]             wbu_seg_selector;

    // Real-mode INT/IRET CS reload: base = selector<<4, limit = FFFFh, code access
    assign eiu_cs_real_desc = {
        {i_eiu_cs_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        8'h9B,
        {4'h0, i_eiu_cs_selector[15: 12]}
    };
    // Far RET/CALL through the SLU in real mode: the SLU only produces a protected-mode descriptor, so it is replaced here with
    // a real-mode hidden descriptor with base=sel<<4 (the EXU path for FAR_JMP already uses the same form).

    assign slu_real_mode_desc = {
        {i_slu_seg_write_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        slu_seg_write_is_cs ? 8'h9B : 8'h93,
        {4'h0, i_slu_seg_write_selector[15: 12]}
    };
    // Shared pipeline predicates for real-mode CS writes and MISC uops.
    assign eiu_cs_real_mode_valid = i_eiu_cs_valid & ~i_protected_mode;
    assign slu_seg_write_is_cs    = (i_slu_seg_write_index == 3'd1);

    wbu u_wbu (
        .i_stage4_valid     (i_exu_valid),
        .o_stage_valid      (),
        .i_stage5_ready     (1'b1),
        .o_stage4_ready     (),
        .i_gpr_write_enable (1'b0),
        .i_gpr_write_index  (3'b0),
        .i_gpr_write_data   (32'h0),
        .o_gpr_write_enable (),
        .o_gpr_write_index  (),
        .o_gpr_write_data   (),
        .i_sreg_write_enable     (i_slu_seg_write_enable |
                                   (eiu_cs_real_mode_valid) |
                                   ((i_exu_seg_es | i_exu_seg_cs | i_exu_seg_ss | i_exu_seg_ds |
                                     i_exu_seg_fs | i_exu_seg_gs) & ~i_protected_mode)),
        .i_sreg_write_index      (i_slu_seg_write_enable ? i_slu_seg_write_index :
                                   ((eiu_cs_real_mode_valid) ? 3'd1 :
                                    (i_exu_seg_gs ? 3'd5 :
                                     i_exu_seg_fs ? 3'd4 :
                                     i_exu_seg_ds ? 3'd3 :
                                     i_exu_seg_ss ? 3'd2 :
                                     i_exu_seg_cs ? 3'd1 : 3'd0))),
        .i_sreg_write_selector   (i_slu_seg_write_enable ? i_slu_seg_write_selector :
                                   ((eiu_cs_real_mode_valid) ? i_eiu_cs_selector :
                                    i_exu_seg_selector)),
        .i_sreg_write_descriptor (i_slu_seg_write_enable ?
                                   (~i_protected_mode ? slu_real_mode_desc :
                                                        i_slu_seg_write_descriptor) :
                                   ((eiu_cs_real_mode_valid) ? eiu_cs_real_desc :
                                    i_exu_seg_descriptor)),
        .o_sreg_write_enable     (),
        .o_sreg_write_index      (),
        .o_sreg_write_selector   (wbu_seg_selector),
        .o_sreg_write_descriptor (o_wrb_seg_write_descriptor),
        .i_flags_write_enable    (i_exu_flags_enable | i_eiu_eflags_we |
                                   (i_eiu_clear_if & i_eiu_ip_valid)),
        .i_flags_write_data      (i_eiu_eflags_we ? i_eiu_eflags_data :
                                   (i_eiu_clear_if ? i_eflags_if_cleared : i_exu_flags_data)),
        .o_flags_write_enable (o_wrb_FLAGS_write_enable),
        .o_flags_write_data   (o_wrb_FLAGS_write_data),
        .i_ip_write_enable       (i_exu_ip_enable |
                                   (i_eiu_ip_valid & ~i_protected_mode) | i_slu_ip_write_enable),
        .i_ip_write_data         (i_slu_ip_write_enable ? i_slu_ip_write_data :
                                   (i_eiu_ip_valid ? i_eiu_new_eip : i_exu_ip_data)),
        .o_ip_write_enable   (o_wbu_ip_enable),
        .o_ip_write_data     (o_wbu_ip_data),
        .i_cr_write_enable   (i_exu_cr_we),
        .i_cr_write_index    (i_exu_cr_index),
        .i_cr_write_data     (i_exu_cr_data),
        .o_cr_write_enable   (),
        .o_cr_write_index    (),
        .o_cr_write_data     (wbu_cr_write_data),
        .i_dr_write_enable   (1'b0),
        .i_dr_write_index    (3'b0),
        .i_dr_write_data     (32'h0),
        .o_dr_write_enable   (),
        .o_dr_write_index    (),
        .o_dr_write_data     (),
        .i_tr_write_enable   (1'b0),
        .i_tr_write_index    (3'b0),
        .i_tr_write_data     (32'h0),
        .o_tr_write_enable   (),
        .o_tr_write_index    (),
        .o_tr_write_data     (),
        .i_gdtr_write_enable (i_exu_gdtr_we),
        .i_gdtr_write_limit  (i_exu_gdtr_limit),
        .i_gdtr_write_base   (i_exu_gdtr_base),
        .o_gdtr_write_enable (o_wrb_gdtr_write_enable),
        .o_gdtr_write_limit  (o_wrb_gdtr_write_limit),
        .o_gdtr_write_base   (o_wrb_gdtr_write_base),
        .i_idtr_write_enable (i_exu_idtr_we),
        .i_idtr_write_limit  (i_exu_idtr_limit),
        .i_idtr_write_base   (i_exu_idtr_base),
        .o_idtr_write_enable (o_wrb_idtr_write_enable),
        .o_idtr_write_limit  (o_wrb_idtr_write_limit),
        .o_idtr_write_base   (o_wrb_idtr_write_base),
        .i_mem_valid         (i_exu_mem_valid),
        .i_mem_write_enable  (i_exu_mem_we),
        .i_mem_address       (i_exu_mem_addr),
        .i_mem_write_data    (i_exu_mem_wdata),
        .o_mem_valid         (),
        .o_mem_write_enable  (),
        .o_mem_address       (),
        .o_mem_write_data    (),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    assign o_wrb_IP_write_enable      = o_wbu_ip_enable;
    assign o_wrb_IP_write_data        = o_wbu_ip_data;
    assign o_wrb_cr0_write_enable     = i_exu_cr_we & (i_exu_cr_index == 3'd0);
    assign o_wrb_cr2_write_enable     = i_page_fault_event | (i_exu_cr_we & (i_exu_cr_index == 3'd2));
    assign o_wrb_cr3_write_enable     = i_exu_cr_we & (i_exu_cr_index == 3'd3);
    assign o_wrb_cr4_write_enable     = i_exu_cr_we & (i_exu_cr_index == 3'd4);
    assign o_wrb_cr_write_data        = i_page_fault_event ? i_pf_cr2_addr : wbu_cr_write_data;
    assign slu_seg_write_es           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd0);
    assign slu_seg_write_cs           = i_slu_seg_write_enable & slu_seg_write_is_cs;
    assign slu_seg_write_ss           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd2);
    assign slu_seg_write_ds           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd3);
    assign slu_seg_write_fs           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd4);
    assign slu_seg_write_gs           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd5);
    assign o_wrb_seg_es_write_enable  = (i_exu_seg_es & ~i_protected_mode) | slu_seg_write_es;
    assign o_wrb_gpr_write_enable_ESP = i_exu_gpr_esp_we | i_eiu_esp_we | i_slu_far_ret_esp_we;
    assign o_wrb_gpr_write_data_ESP   = i_slu_far_ret_esp_we ? i_slu_far_ret_new_esp_r :
                                          i_eiu_esp_we ? i_eiu_esp_data : i_exu_gpr_esp_data;
    assign o_wrb_seg_cs_write_enable  = (i_exu_seg_cs & ~i_protected_mode) |
                                         (eiu_cs_real_mode_valid) |
                                         slu_seg_write_cs;
    assign o_wrb_seg_write_selector   = (eiu_cs_real_mode_valid) ?
                                         i_eiu_cs_selector : wbu_seg_selector;
    assign o_wrb_seg_ss_write_enable  = (i_exu_seg_ss & ~i_protected_mode) | slu_seg_write_ss;
    assign o_wrb_seg_ds_write_enable  = (i_exu_seg_ds & ~i_protected_mode) | slu_seg_write_ds;
    assign o_wrb_seg_fs_write_enable  = (i_exu_seg_fs & ~i_protected_mode) | slu_seg_write_fs;
    assign o_wrb_seg_gs_write_enable  = (i_exu_seg_gs & ~i_protected_mode) | slu_seg_write_gs;
    assign o_fpu_exception            = i_fpu_exception_r;

endmodule
