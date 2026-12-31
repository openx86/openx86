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
//  File       : wbu_pipeline_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify wbu_pipeline behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify wbu_pipeline behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module wbu_pipeline_tb;

    logic        [31: 0]                i_eflags_if_cleared;
    logic                               i_eiu_clear_if;
    logic        [15: 0]                i_eiu_cs_selector;
    logic                               i_eiu_cs_valid;
    logic        [31: 0]                i_eiu_eflags_data;
    logic                               i_eiu_eflags_we;
    logic        [31: 0]                i_eiu_esp_data;
    logic                               i_eiu_esp_we;
    logic                               i_eiu_ip_valid;
    logic        [31: 0]                i_eiu_new_eip;
    logic        [31: 0]                i_exu_cr_data;
    logic        [ 2: 0]                i_exu_cr_index;
    logic                               i_exu_cr_we;
    logic        [31: 0]                i_exu_flags_data;
    logic                               i_exu_flags_enable;
    logic        [31: 0]                i_exu_gdtr_base;
    logic        [15: 0]                i_exu_gdtr_limit;
    logic                               i_exu_gdtr_we;
    logic        [31: 0]                i_exu_gpr_esp_data;
    logic                               i_exu_gpr_esp_we;
    logic        [31: 0]                i_exu_idtr_base;
    logic        [15: 0]                i_exu_idtr_limit;
    logic                               i_exu_idtr_we;
    logic        [31: 0]                i_exu_ip_data;
    logic                               i_exu_ip_enable;
    logic        [31: 0]                i_exu_mem_addr;
    logic                               i_exu_mem_valid;
    logic        [31: 0]                i_exu_mem_wdata;
    logic                               i_exu_mem_we;
    logic                               i_exu_seg_cs;
    logic        [63: 0]                i_exu_seg_descriptor;
    logic                               i_exu_seg_ds;
    logic                               i_exu_seg_es;
    logic                               i_exu_seg_fs;
    logic                               i_exu_seg_gs;
    logic        [15: 0]                i_exu_seg_selector;
    logic                               i_exu_seg_ss;
    logic                               i_exu_valid;
    logic                               i_protected_mode;
    logic                               i_page_fault_event;
    logic        [31: 0]                i_pf_cr2_addr;
    logic                               i_slu_far_ret_esp_we;
    logic        [31: 0]                i_slu_far_ret_new_esp_r;
    logic        [31: 0]                i_slu_ip_write_data;
    logic                               i_slu_ip_write_enable;
    logic        [63: 0]                i_slu_seg_write_descriptor;
    logic                               i_slu_seg_write_enable;
    logic        [ 2: 0]                i_slu_seg_write_index;
    logic        [15: 0]                i_slu_seg_write_selector;
    logic        [31: 0]                o_wrb_FLAGS_write_data;
    logic                               o_wrb_FLAGS_write_enable;
    logic        [31: 0]                o_wrb_IP_write_data;
    logic                               o_wrb_IP_write_enable;
    logic                               o_wrb_cr0_write_enable;
    logic                               o_wrb_cr2_write_enable;
    logic                               o_wrb_cr3_write_enable;
    logic                               o_wrb_cr4_write_enable;
    logic        [31: 0]                o_wrb_cr_write_data;
    logic        [31: 0]                o_wrb_gdtr_write_base;
    logic                               o_wrb_gdtr_write_enable;
    logic        [15: 0]                o_wrb_gdtr_write_limit;
    logic        [31: 0]                o_wrb_gpr_write_data_ESP;
    logic                               o_wrb_gpr_write_enable_ESP;
    logic        [31: 0]                o_wrb_idtr_write_base;
    logic                               o_wrb_idtr_write_enable;
    logic        [15: 0]                o_wrb_idtr_write_limit;
    logic                               o_wrb_seg_cs_write_enable;
    logic                               o_wrb_seg_ds_write_enable;
    logic                               o_wrb_seg_es_write_enable;
    logic                               o_wrb_seg_fs_write_enable;
    logic                               o_wrb_seg_gs_write_enable;
    logic                               o_wrb_seg_ss_write_enable;
    logic        [63: 0]                o_wrb_seg_write_descriptor;
    logic        [15: 0]                o_wrb_seg_write_selector;
    logic        [31: 0]                o_wbu_ip_data;
    logic                               o_wbu_ip_enable;
    logic                               clk;
    logic                               rst_n;

    wbu_pipeline dut (
        .i_eflags_if_cleared        (i_eflags_if_cleared),
        .i_eiu_clear_if             (i_eiu_clear_if),
        .i_eiu_cs_selector          (i_eiu_cs_selector),
        .i_eiu_cs_valid             (i_eiu_cs_valid),
        .i_eiu_eflags_data          (i_eiu_eflags_data),
        .i_eiu_eflags_we            (i_eiu_eflags_we),
        .i_eiu_esp_data             (i_eiu_esp_data),
        .i_eiu_esp_we               (i_eiu_esp_we),
        .i_eiu_ip_valid             (i_eiu_ip_valid),
        .i_eiu_new_eip              (i_eiu_new_eip),
        .i_exu_cr_data              (i_exu_cr_data),
        .i_exu_cr_index             (i_exu_cr_index),
        .i_exu_cr_we                (i_exu_cr_we),
        .i_exu_flags_data           (i_exu_flags_data),
        .i_exu_flags_enable         (i_exu_flags_enable),
        .i_exu_gdtr_base            (i_exu_gdtr_base),
        .i_exu_gdtr_limit           (i_exu_gdtr_limit),
        .i_exu_gdtr_we              (i_exu_gdtr_we),
        .i_exu_gpr_esp_data         (i_exu_gpr_esp_data),
        .i_exu_gpr_esp_we           (i_exu_gpr_esp_we),
        .i_exu_idtr_base            (i_exu_idtr_base),
        .i_exu_idtr_limit           (i_exu_idtr_limit),
        .i_exu_idtr_we              (i_exu_idtr_we),
        .i_exu_ip_data              (i_exu_ip_data),
        .i_exu_ip_enable            (i_exu_ip_enable),
        .i_exu_mem_addr             (i_exu_mem_addr),
        .i_exu_mem_valid            (i_exu_mem_valid),
        .i_exu_mem_wdata            (i_exu_mem_wdata),
        .i_exu_mem_we               (i_exu_mem_we),
        .i_exu_seg_cs               (i_exu_seg_cs),
        .i_exu_seg_descriptor       (i_exu_seg_descriptor),
        .i_exu_seg_ds               (i_exu_seg_ds),
        .i_exu_seg_es               (i_exu_seg_es),
        .i_exu_seg_fs               (i_exu_seg_fs),
        .i_exu_seg_gs               (i_exu_seg_gs),
        .i_exu_seg_selector         (i_exu_seg_selector),
        .i_exu_seg_ss               (i_exu_seg_ss),
        .i_exu_valid                (i_exu_valid),
        .i_protected_mode           (i_protected_mode),
        .i_page_fault_event         (i_page_fault_event),
        .i_pf_cr2_addr              (i_pf_cr2_addr),
        .i_slu_far_ret_esp_we       (i_slu_far_ret_esp_we),
        .i_slu_far_ret_new_esp_r    (i_slu_far_ret_new_esp_r),
        .i_slu_ip_write_data        (i_slu_ip_write_data),
        .i_slu_ip_write_enable      (i_slu_ip_write_enable),
        .i_slu_seg_write_descriptor (i_slu_seg_write_descriptor),
        .i_slu_seg_write_enable     (i_slu_seg_write_enable),
        .i_slu_seg_write_index      (i_slu_seg_write_index),
        .i_slu_seg_write_selector   (i_slu_seg_write_selector),
        .o_wrb_FLAGS_write_data     (o_wrb_FLAGS_write_data),
        .o_wrb_FLAGS_write_enable   (o_wrb_FLAGS_write_enable),
        .o_wrb_IP_write_data        (o_wrb_IP_write_data),
        .o_wrb_IP_write_enable      (o_wrb_IP_write_enable),
        .o_wrb_cr0_write_enable     (o_wrb_cr0_write_enable),
        .o_wrb_cr2_write_enable     (o_wrb_cr2_write_enable),
        .o_wrb_cr3_write_enable     (o_wrb_cr3_write_enable),
        .o_wrb_cr4_write_enable     (o_wrb_cr4_write_enable),
        .o_wrb_cr_write_data        (o_wrb_cr_write_data),
        .o_wrb_gdtr_write_base      (o_wrb_gdtr_write_base),
        .o_wrb_gdtr_write_enable    (o_wrb_gdtr_write_enable),
        .o_wrb_gdtr_write_limit     (o_wrb_gdtr_write_limit),
        .o_wrb_gpr_write_data_ESP   (o_wrb_gpr_write_data_ESP),
        .o_wrb_gpr_write_enable_ESP (o_wrb_gpr_write_enable_ESP),
        .o_wrb_idtr_write_base      (o_wrb_idtr_write_base),
        .o_wrb_idtr_write_enable    (o_wrb_idtr_write_enable),
        .o_wrb_idtr_write_limit     (o_wrb_idtr_write_limit),
        .o_wrb_seg_cs_write_enable  (o_wrb_seg_cs_write_enable),
        .o_wrb_seg_ds_write_enable  (o_wrb_seg_ds_write_enable),
        .o_wrb_seg_es_write_enable  (o_wrb_seg_es_write_enable),
        .o_wrb_seg_fs_write_enable  (o_wrb_seg_fs_write_enable),
        .o_wrb_seg_gs_write_enable  (o_wrb_seg_gs_write_enable),
        .o_wrb_seg_ss_write_enable  (o_wrb_seg_ss_write_enable),
        .o_wrb_seg_write_descriptor (o_wrb_seg_write_descriptor),
        .o_wrb_seg_write_selector   (o_wrb_seg_write_selector),
        .o_wbu_ip_data              (o_wbu_ip_data),
        .o_wbu_ip_enable            (o_wbu_ip_enable),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_eflags_if_cleared = '0;
        i_eiu_clear_if = '0;
        i_eiu_cs_selector = '0;
        i_eiu_cs_valid = '0;
        i_eiu_eflags_data = '0;
        i_eiu_eflags_we = '0;
        i_eiu_esp_data = '0;
        i_eiu_esp_we = '0;
        i_eiu_ip_valid = '0;
        i_eiu_new_eip = '0;
        i_exu_cr_data = '0;
        i_exu_cr_index = '0;
        i_exu_cr_we = '0;
        i_exu_flags_data = '0;
        i_exu_flags_enable = '0;
        i_exu_gdtr_base = '0;
        i_exu_gdtr_limit = '0;
        i_exu_gdtr_we = '0;
        i_exu_gpr_esp_data = '0;
        i_exu_gpr_esp_we = '0;
        i_exu_idtr_base = '0;
        i_exu_idtr_limit = '0;
        i_exu_idtr_we = '0;
        i_exu_ip_data = '0;
        i_exu_ip_enable = '0;
        i_exu_mem_addr = '0;
        i_exu_mem_valid = '0;
        i_exu_mem_wdata = '0;
        i_exu_mem_we = '0;
        i_exu_seg_cs = '0;
        i_exu_seg_descriptor = '0;
        i_exu_seg_ds = '0;
        i_exu_seg_es = '0;
        i_exu_seg_fs = '0;
        i_exu_seg_gs = '0;
        i_exu_seg_selector = '0;
        i_exu_seg_ss = '0;
        i_exu_valid = '0;
        i_protected_mode = '0;
        i_page_fault_event = '0;
        i_pf_cr2_addr = '0;
        i_slu_far_ret_esp_we = '0;
        i_slu_far_ret_new_esp_r = '0;
        i_slu_ip_write_data = '0;
        i_slu_ip_write_enable = '0;
        i_slu_seg_write_descriptor = '0;
        i_slu_seg_write_enable = '0;
        i_slu_seg_write_index = '0;
        i_slu_seg_write_selector = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_page_fault_event = 1'b1;
        i_pf_cr2_addr = 32'hdeadbeef;
        i_exu_cr_we = 1'b1;
        i_exu_cr_index = 3'd4;
        #1;
        if (!o_wrb_cr2_write_enable || !o_wrb_cr4_write_enable || o_wrb_cr_write_data != 32'hdeadbeef)
            $fatal(1, "FAIL page fault writeback");
        i_exu_gpr_esp_we = 1'b1;
        i_exu_gpr_esp_data = 32'h1111;
        i_eiu_esp_we = 1'b1;
        i_eiu_esp_data = 32'h2222;
        i_slu_far_ret_esp_we = 1'b1;
        i_slu_far_ret_new_esp_r = 32'h3333;
        #1;
        if (!o_wrb_gpr_write_enable_ESP || o_wrb_gpr_write_data_ESP != 32'h3333)
            $fatal(1, "FAIL ESP priority");
        i_eiu_cs_valid = 1'b1;
        i_eiu_cs_selector = 16'h1234;
        #1;
        if (!o_wrb_seg_cs_write_enable || o_wrb_seg_write_selector != 16'h1234 ||
            o_wrb_seg_write_descriptor[15: 8] != 8'h9b)
            $fatal(1, "FAIL real mode CS");
        i_exu_flags_enable = 1'b1;
        i_exu_flags_data = 32'h1234_5678;
        i_eiu_eflags_we = 1'b1;
        i_eiu_eflags_data = 32'h8765_4321;
        i_exu_ip_enable = 1'b1;
        i_exu_ip_data = 32'h1000;
        i_eiu_ip_valid = 1'b1;
        i_eiu_new_eip = 32'h2000;
        i_slu_ip_write_enable = 1'b1;
        i_slu_ip_write_data = 32'h3000;
        i_exu_gdtr_we = 1'b1;
        i_exu_gdtr_limit = 16'h1234;
        i_exu_gdtr_base = 32'h5678_0000;
        i_exu_idtr_we = 1'b1;
        i_exu_idtr_limit = 16'habcd;
        i_exu_idtr_base = 32'h1234_0000;
        #1;
        if (!o_wrb_FLAGS_write_enable || o_wrb_FLAGS_write_data != 32'h8765_4321 ||
            !o_wbu_ip_enable || o_wbu_ip_data != 32'h3000 ||
            !o_wrb_IP_write_enable || o_wrb_IP_write_data != 32'h3000)
            $fatal(1, "FAIL flags or IP priority");
        if (!o_wrb_gdtr_write_enable || o_wrb_gdtr_write_limit != 16'h1234 ||
            o_wrb_gdtr_write_base != 32'h5678_0000 || !o_wrb_idtr_write_enable ||
            o_wrb_idtr_write_limit != 16'habcd || o_wrb_idtr_write_base != 32'h1234_0000)
            $fatal(1, "FAIL descriptor table writeback");
        $display("PASS wbu_pipeline_tb");
        $finish;
    end

endmodule
