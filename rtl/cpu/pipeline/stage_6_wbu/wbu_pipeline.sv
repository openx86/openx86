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
//  File       : wbu_pipeline.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-31 06:42:14 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Arbitrate architectural writeback and authorize bus writes.
// ----------------------------------------------------------------------------
//  Description:
//  Combinational logic selects execution, interrupt, segment and page-fault
//  updates. Faulting execution writes are suppressed while exception delivery
//  remains eligible. GPR lanes, system registers,
//  x87 state and bus requests pass through the writeback interface.
//
//  The module has no internal clocked state. Multicycle transaction progress
//  is maintained by the execution and bus controllers.
// ============================================================================

`include "openx86_defs.h.sv"

module wbu_pipeline (
    input  logic [31: 0] i_eflags_if_cleared,
    input  logic         i_eiu_clear_if,
    input  logic [15: 0] i_eiu_cs_selector,
    input  logic         i_eiu_cs_valid,
    input  logic [31: 0] i_eiu_eflags_data,
    input  logic         i_eiu_eflags_we,
    input  logic [31: 0] i_eiu_esp_data,
    input  logic         i_eiu_esp_we,
    input  logic         i_eiu_ip_valid,
    input  logic [31: 0] i_eiu_new_eip,
    input  logic [31: 0] i_exu_cr_data,
    input  logic [2: 0]  i_exu_cr_index,
    input  logic         i_exu_cr_we,
    input  logic [31: 0] i_exu_flags_data,
    input  logic         i_exu_flags_enable,
    input  logic [31: 0] i_exu_gdtr_base,
    input  logic [15: 0] i_exu_gdtr_limit,
    input  logic         i_exu_gdtr_we,
    input  logic [31: 0] i_exu_gpr_esp_data,
    input  logic         i_exu_gpr_esp_we,
    input  logic [31: 0] i_exu_idtr_base,
    input  logic [15: 0] i_exu_idtr_limit,
    input  logic         i_exu_idtr_we,
    input  logic [31: 0] i_exu_ip_data,
    input  logic         i_exu_ip_enable,
    input  logic [31: 0] i_exu_mem_addr,
    input  logic         i_exu_mem_valid,
    input  logic [31: 0] i_exu_mem_wdata,
    input  logic         i_exu_mem_we,
    input  logic         i_exu_seg_cs,
    input  logic [63: 0] i_exu_seg_descriptor,
    input  logic         i_exu_seg_ds,
    input  logic         i_exu_seg_es,
    input  logic         i_exu_seg_fs,
    input  logic         i_exu_seg_gs,
    input  logic [15: 0] i_exu_seg_selector,
    input  logic         i_exu_seg_ss,
    input  logic         i_exu_valid,
    input  logic         i_protected_mode,
    input  logic         i_page_fault_event,
    input  logic [31: 0] i_pf_cr2_addr,
    input  logic         i_slu_far_ret_esp_we,
    input  logic [31: 0] i_slu_far_ret_new_esp_r,
    input  logic [31: 0] i_slu_ip_write_data,
    input  logic         i_slu_ip_write_enable,
    input  logic [63: 0] i_slu_seg_write_descriptor,
    input  logic         i_slu_seg_write_enable,
    input  logic [2: 0]  i_slu_seg_write_index,
    input  logic [15: 0] i_slu_seg_write_selector,
    output logic [31: 0] o_wrb_FLAGS_write_data,
    output logic         o_wrb_FLAGS_write_enable,
    output logic [31: 0] o_wrb_IP_write_data,
    output logic         o_wrb_IP_write_enable,
    output logic         o_wrb_cr0_write_enable,
    output logic         o_wrb_cr2_write_enable,
    output logic         o_wrb_cr3_write_enable,
    output logic         o_wrb_cr4_write_enable,
    output logic [31: 0] o_wrb_cr_write_data,
    output logic [31: 0] o_wrb_cr2_write_data,
    output logic [31: 0] o_wrb_gdtr_write_base,
    output logic         o_wrb_gdtr_write_enable,
    output logic [15: 0] o_wrb_gdtr_write_limit,
    output logic [31: 0] o_wrb_gpr_write_data_ESP,
    output logic         o_wrb_gpr_write_enable_ESP,
    output logic [31: 0] o_wrb_idtr_write_base,
    output logic         o_wrb_idtr_write_enable,
    output logic [15: 0] o_wrb_idtr_write_limit,
    output logic         o_wrb_seg_cs_write_enable,
    output logic         o_wrb_seg_ds_write_enable,
    output logic         o_wrb_seg_es_write_enable,
    output logic         o_wrb_seg_fs_write_enable,
    output logic         o_wrb_seg_gs_write_enable,
    output logic         o_wrb_seg_ss_write_enable,
    output logic [63: 0] o_wrb_seg_write_descriptor,
    output logic [15: 0] o_wrb_seg_write_selector,
    output logic [31: 0] o_wbu_ip_data,
    output logic         o_wbu_ip_enable,
    input  logic [7: 0] i_gpr_write_enable_dword,
    output logic [7: 0] o_gpr_write_enable_dword,
    input  logic [7: 0][31: 0] i_gpr_write_data_dword,
    output logic [7: 0][31: 0] o_gpr_write_data_dword,
    input  logic [7: 0] i_gpr_write_enable_word,
    output logic [7: 0] o_gpr_write_enable_word,
    input  logic [7: 0][15: 0] i_gpr_write_data_word,
    output logic [7: 0][15: 0] o_gpr_write_data_word,
    input  logic [3: 0] i_gpr_write_enable_low,
    output logic [3: 0] o_gpr_write_enable_low,
    input  logic [3: 0][7: 0] i_gpr_write_data_low,
    output logic [3: 0][7: 0] o_gpr_write_data_low,
    input  logic [3: 0] i_gpr_write_enable_high,
    output logic [3: 0] o_gpr_write_enable_high,
    input  logic [3: 0][7: 0] i_gpr_write_data_high,
    output logic [3: 0][7: 0] o_gpr_write_data_high,
    input  logic  i_sr_msr_write_valid,
    output logic  o_sr_msr_write_valid,
    input  logic [31: 0] i_sr_msr_address,
    output logic [31: 0] o_sr_msr_address,
    input  logic [63: 0] i_sr_msr_wdata,
    output logic [63: 0] o_sr_msr_wdata,
    input  logic  i_sr_ldt_we,
    output logic  o_sr_ldt_we,
    input  logic [15: 0] i_sr_ldt_wdata,
    output logic [15: 0] o_sr_ldt_wdata,
    input  logic  i_sr_tr_sel_we,
    output logic  o_sr_tr_sel_we,
    input  logic [15: 0] i_sr_tr_sel_wdata,
    output logic [15: 0] o_sr_tr_sel_wdata,
    input  logic  i_sr_dr_we,
    output logic  o_sr_dr_we,
    input  logic [2: 0] i_sr_dr_widx,
    output logic [2: 0] o_sr_dr_widx,
    input  logic [31: 0] i_sr_dr_wdata,
    output logic [31: 0] o_sr_dr_wdata,
    input  logic  i_sr_testreg_we,
    output logic  o_sr_testreg_we,
    input  logic [2: 0] i_sr_testreg_widx,
    output logic [2: 0] o_sr_testreg_widx,
    input  logic [31: 0] i_sr_testreg_wdata,
    output logic [31: 0] o_sr_testreg_wdata,
    input  logic [7: 0] i_fpu_st_we,
    output logic [7: 0] o_fpu_st_we,
    input  logic [7: 0][79: 0] i_fpu_st_wdata,
    output logic [7: 0][79: 0] o_fpu_st_wdata,
    input  logic  i_fpu_fcw_we,
    output logic  o_fpu_fcw_we,
    input  logic [15: 0] i_fpu_fcw_wdata,
    output logic [15: 0] o_fpu_fcw_wdata,
    input  logic  i_fpu_fsw_we,
    output logic  o_fpu_fsw_we,
    input  logic [15: 0] i_fpu_fsw_wdata,
    output logic [15: 0] o_fpu_fsw_wdata,
    input  logic  i_fast_seg_valid,
    input  logic [15: 0] i_fast_seg_cs_selector,
    input  logic [15: 0] i_fast_seg_ss_selector,
    input  logic [63: 0] i_fast_seg_cs_descriptor,
    input  logic [63: 0] i_fast_seg_ss_descriptor,
    output logic [15: 0] o_cs_selector,
    output logic [63: 0] o_cs_descriptor,
    output logic [15: 0] o_ss_selector,
    output logic [63: 0] o_ss_descriptor,
    input   logic          i_exu_write_kill,
    input   logic          i_bus_exception_delivery,
    input   logic          i_bus_valid,
    output  logic          o_bus_valid,
    input   logic          i_bus_we,
    output  logic          o_bus_we,
    input   logic [31: 0]  i_bus_addr,
    output  logic [31: 0]  o_bus_addr,
    input   logic [31: 0]  i_bus_wdata,
    output  logic [31: 0]  o_bus_wdata,
    input   logic          i_bus_io,
    output  logic          o_bus_io,
    input   logic [1: 0]   i_bus_size,
    output  logic [1: 0]   o_bus_size,
    input  logic         clk,
    input  logic         rst_n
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

    assign wbu_seg_selector = i_slu_seg_write_enable ? i_slu_seg_write_selector :
                              eiu_cs_real_mode_valid ? i_eiu_cs_selector : i_exu_seg_selector;
    assign o_wrb_seg_write_descriptor =
        i_slu_seg_write_enable ? (~i_protected_mode ? slu_real_mode_desc : i_slu_seg_write_descriptor) :
        eiu_cs_real_mode_valid ? eiu_cs_real_desc : i_exu_seg_descriptor;
    assign o_wrb_FLAGS_write_enable = (i_exu_flags_enable & ~i_exu_write_kill) | i_eiu_eflags_we |
                                      (i_eiu_clear_if & i_eiu_ip_valid);
    assign o_wrb_FLAGS_write_data = i_eiu_eflags_we ? i_eiu_eflags_data :
                                   i_eiu_clear_if ? i_eflags_if_cleared : i_exu_flags_data;
    assign o_wbu_ip_enable = (i_exu_ip_enable & ~i_exu_write_kill) | (i_eiu_ip_valid & ~i_protected_mode) |
                             i_slu_ip_write_enable;
    assign o_wbu_ip_data = i_slu_ip_write_enable ? i_slu_ip_write_data :
                           i_eiu_ip_valid ? i_eiu_new_eip : i_exu_ip_data;
    assign wbu_cr_write_data = i_exu_cr_data;
    assign o_wrb_gdtr_write_enable = i_exu_gdtr_we & ~i_exu_write_kill;
    assign o_wrb_gdtr_write_limit = i_exu_gdtr_limit;
    assign o_wrb_gdtr_write_base = i_exu_gdtr_base;
    assign o_wrb_idtr_write_enable = i_exu_idtr_we & ~i_exu_write_kill;
    assign o_wrb_idtr_write_limit = i_exu_idtr_limit;
    assign o_wrb_idtr_write_base = i_exu_idtr_base;

    assign o_wrb_IP_write_enable      = o_wbu_ip_enable;
    assign o_wrb_IP_write_data        = o_wbu_ip_data;
    assign o_wrb_cr0_write_enable     = i_exu_cr_we & ~i_exu_write_kill & (i_exu_cr_index == 3'd0);
    assign o_wrb_cr2_write_enable     = i_page_fault_event | (i_exu_cr_we & ~i_exu_write_kill & (i_exu_cr_index == 3'd2));
    assign o_wrb_cr3_write_enable     = i_exu_cr_we & ~i_exu_write_kill & (i_exu_cr_index == 3'd3);
    assign o_wrb_cr4_write_enable     = i_exu_cr_we & ~i_exu_write_kill & (i_exu_cr_index == 3'd4);
    assign o_wrb_cr_write_data        = wbu_cr_write_data;
    assign o_wrb_cr2_write_data       = i_page_fault_event ? i_pf_cr2_addr : wbu_cr_write_data;
    assign slu_seg_write_es           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd0);
    assign slu_seg_write_cs           = i_slu_seg_write_enable & slu_seg_write_is_cs;
    assign slu_seg_write_ss           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd2);
    assign slu_seg_write_ds           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd3);
    assign slu_seg_write_fs           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd4);
    assign slu_seg_write_gs           = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd5);
    assign o_wrb_seg_es_write_enable  = (i_exu_seg_es & ~i_protected_mode & ~i_exu_write_kill) | slu_seg_write_es;
    assign o_wrb_gpr_write_enable_ESP = (i_exu_gpr_esp_we & ~i_exu_write_kill) | i_eiu_esp_we | i_slu_far_ret_esp_we;
    assign o_wrb_gpr_write_data_ESP   = i_slu_far_ret_esp_we ? i_slu_far_ret_new_esp_r :
                                          i_eiu_esp_we ? i_eiu_esp_data : i_exu_gpr_esp_data;
    assign o_wrb_seg_cs_write_enable  = (i_exu_seg_cs & ~i_protected_mode & ~i_exu_write_kill) |
                                         (eiu_cs_real_mode_valid) |
                                         slu_seg_write_cs | (i_fast_seg_valid & ~i_exu_write_kill);
    assign o_wrb_seg_write_selector   = wbu_seg_selector;
    assign o_wrb_seg_ss_write_enable  = (i_exu_seg_ss & ~i_protected_mode & ~i_exu_write_kill) | slu_seg_write_ss | (i_fast_seg_valid & ~i_exu_write_kill);
    assign o_wrb_seg_ds_write_enable  = (i_exu_seg_ds & ~i_protected_mode & ~i_exu_write_kill) | slu_seg_write_ds;
    assign o_wrb_seg_fs_write_enable  = (i_exu_seg_fs & ~i_protected_mode & ~i_exu_write_kill) | slu_seg_write_fs;
    assign o_wrb_seg_gs_write_enable  = (i_exu_seg_gs & ~i_protected_mode & ~i_exu_write_kill) | slu_seg_write_gs;

    assign o_gpr_write_enable_dword[7: 5] = i_gpr_write_enable_dword[7: 5] & {3{~i_exu_write_kill}};
    assign o_gpr_write_enable_dword[3: 0] = i_gpr_write_enable_dword[3: 0] & {4{~i_exu_write_kill}};
    assign o_gpr_write_enable_dword[4] = o_wrb_gpr_write_enable_ESP;
    assign o_gpr_write_data_dword[7: 5] = i_gpr_write_data_dword[7: 5];
    assign o_gpr_write_data_dword[3: 0] = i_gpr_write_data_dword[3: 0];
    assign o_gpr_write_data_dword[4] = o_wrb_gpr_write_data_ESP;
    assign o_gpr_write_enable_word = i_gpr_write_enable_word & {8{~i_exu_write_kill}};
    assign o_gpr_write_data_word = i_gpr_write_data_word;
    assign o_gpr_write_enable_low = i_gpr_write_enable_low & {4{~i_exu_write_kill}};
    assign o_gpr_write_data_low = i_gpr_write_data_low;
    assign o_gpr_write_enable_high = i_gpr_write_enable_high & {4{~i_exu_write_kill}};
    assign o_gpr_write_data_high = i_gpr_write_data_high;
    assign o_sr_msr_write_valid = i_sr_msr_write_valid & ~i_exu_write_kill;
    assign o_sr_msr_address = i_sr_msr_address;
    assign o_sr_msr_wdata = i_sr_msr_wdata;
    assign o_sr_ldt_we = i_sr_ldt_we & ~i_exu_write_kill;
    assign o_sr_ldt_wdata = i_sr_ldt_wdata;
    assign o_sr_tr_sel_we = i_sr_tr_sel_we & ~i_exu_write_kill;
    assign o_sr_tr_sel_wdata = i_sr_tr_sel_wdata;
    assign o_sr_dr_we = i_sr_dr_we & ~i_exu_write_kill;
    assign o_sr_dr_widx = i_sr_dr_widx;
    assign o_sr_dr_wdata = i_sr_dr_wdata;
    assign o_sr_testreg_we = i_sr_testreg_we & ~i_exu_write_kill;
    assign o_sr_testreg_widx = i_sr_testreg_widx;
    assign o_sr_testreg_wdata = i_sr_testreg_wdata;
    assign o_fpu_st_we = i_fpu_st_we & {8{~i_exu_write_kill}};
    assign o_fpu_st_wdata = i_fpu_st_wdata;
    assign o_fpu_fcw_we = i_fpu_fcw_we & ~i_exu_write_kill;
    assign o_fpu_fcw_wdata = i_fpu_fcw_wdata;
    assign o_fpu_fsw_we = i_fpu_fsw_we & ~i_exu_write_kill;
    assign o_fpu_fsw_wdata = i_fpu_fsw_wdata;
    assign o_cs_selector = i_fast_seg_valid ? i_fast_seg_cs_selector : o_wrb_seg_write_selector;
    assign o_cs_descriptor = i_fast_seg_valid ? i_fast_seg_cs_descriptor : o_wrb_seg_write_descriptor;
    assign o_ss_selector = i_fast_seg_valid ? i_fast_seg_ss_selector : o_wrb_seg_write_selector;
    assign o_ss_descriptor = i_fast_seg_valid ? i_fast_seg_ss_descriptor : o_wrb_seg_write_descriptor;
    assign o_bus_valid = i_bus_valid & (~i_bus_we | ~i_exu_write_kill | i_bus_exception_delivery);
    assign o_bus_we = i_bus_we & (~i_exu_write_kill | i_bus_exception_delivery);
    assign o_bus_addr = i_bus_addr;
    assign o_bus_wdata = i_bus_wdata;
    assign o_bus_io = i_bus_io;
    assign o_bus_size = i_bus_size;

endmodule
