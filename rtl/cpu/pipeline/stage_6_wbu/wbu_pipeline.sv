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
    input  logic [31: 0] i_eflags_if_cleared, // Eflags if cleared
    input  logic         i_eiu_clear_if, // Interrupt delivery unit clear if
    input  logic [15: 0] i_eiu_cs_selector, // Interrupt delivery unit chip select selector
    input  logic         i_eiu_cs_valid, // Indicates a valid interrupt delivery unit chip select transfer
    input  logic [31: 0] i_eiu_eflags_data, // Interrupt delivery unit eflags data
    input  logic         i_eiu_eflags_we, // Interrupt delivery unit eflags write enable
    input  logic [31: 0] i_eiu_esp_data, // Interrupt delivery unit esp data
    input  logic         i_eiu_esp_we, // Interrupt delivery unit esp write enable
    input  logic         i_eiu_ip_valid, // Indicates a valid interrupt delivery unit instruction pointer transfer
    input  logic [31: 0] i_eiu_new_eip, // Interrupt delivery unit new instruction pointer
    input  logic [31: 0] i_exu_cr_data, // Execution unit control register data
    input  logic [2: 0]  i_exu_cr_index, // Execution unit control register index
    input  logic         i_exu_cr_we, // Execution unit control register write enable
    input  logic [31: 0] i_exu_flags_data, // Execution unit flags data
    input  logic         i_exu_flags_enable, // Enables execution unit flags
    input  logic [31: 0] i_exu_gdtr_base, // Execution unit GDTR base
    input  logic [15: 0] i_exu_gdtr_limit, // Execution unit GDTR limit
    input  logic         i_exu_gdtr_we, // Execution unit GDTR write enable
    input  logic [31: 0] i_exu_gpr_esp_data, // Execution unit general-purpose register esp data
    input  logic         i_exu_gpr_esp_we, // Execution unit general-purpose register esp write enable
    input  logic [31: 0] i_exu_idtr_base, // Execution unit IDTR base
    input  logic [15: 0] i_exu_idtr_limit, // Execution unit IDTR limit
    input  logic         i_exu_idtr_we, // Execution unit IDTR write enable
    input  logic [31: 0] i_exu_ip_data, // Execution unit instruction pointer data
    input  logic         i_exu_ip_enable, // Enables execution unit instruction pointer
    input  logic [31: 0] i_exu_mem_addr, // Execution unit memory address
    input  logic         i_exu_mem_valid, // Indicates a valid execution unit memory transfer
    input  logic [31: 0] i_exu_mem_wdata, // Execution unit memory write data
    input  logic         i_exu_mem_we, // Execution unit memory write enable
    input  logic         i_exu_seg_cs, // Execution unit segment chip select
    input  logic [63: 0] i_exu_seg_descriptor, // Execution unit segment descriptor
    input  logic         i_exu_seg_ds, // Execution unit segment ds
    input  logic         i_exu_seg_es, // Execution unit segment es
    input  logic         i_exu_seg_fs, // Execution unit segment fs
    input  logic         i_exu_seg_gs, // Execution unit segment gs
    input  logic [15: 0] i_exu_seg_selector, // Execution unit segment selector
    input  logic         i_exu_seg_ss, // Execution unit segment ss
    input  logic         i_exu_valid, // Indicates a valid execution unit transfer
    input  logic         i_protected_mode, // Protected mode
    input  logic         i_page_fault_event, // Page fault event
    input  logic [31: 0] i_pf_cr2_addr, // Page fault cr2 address
    input  logic         i_slu_far_ret_esp_we, // Slu far return esp write enable
    input  logic [31: 0] i_slu_far_ret_new_esp_r, // Slu far return new esp read
    input  logic [31: 0] i_slu_ip_write_data, // Slu instruction pointer write data
    input  logic         i_slu_ip_write_enable, // Enables slu instruction pointer write
    input  logic [63: 0] i_slu_seg_write_descriptor, // Slu segment write descriptor
    input  logic         i_slu_seg_write_enable, // Enables slu segment write
    input  logic [2: 0]  i_slu_seg_write_index, // Slu segment write index
    input  logic [15: 0] i_slu_seg_write_selector, // Slu segment write selector
    output logic [31: 0] o_wrb_FLAGS_write_data, // Writeback flags write data
    output logic         o_wrb_FLAGS_write_enable, // Enables writeback flags write
    output logic [31: 0] o_wrb_IP_write_data, // Writeback instruction pointer write data
    output logic         o_wrb_IP_write_enable, // Enables writeback instruction pointer write
    output logic         o_wrb_cr0_write_enable, // Enables writeback CR0 write
    output logic         o_wrb_cr2_write_enable, // Enables writeback cr2 write
    output logic         o_wrb_cr3_write_enable, // Enables writeback CR3 write
    output logic         o_wrb_cr4_write_enable, // Enables writeback CR4 write
    output logic [31: 0] o_wrb_cr_write_data, // Writeback control register write data
    output logic [31: 0] o_wrb_cr2_write_data, // Writeback cr2 write data
    output logic [31: 0] o_wrb_gdtr_write_base, // Writeback GDTR write base
    output logic         o_wrb_gdtr_write_enable, // Enables writeback GDTR write
    output logic [15: 0] o_wrb_gdtr_write_limit, // Writeback GDTR write limit
    output logic [31: 0] o_wrb_gpr_write_data_ESP, // Writeback general-purpose register write data esp
    output logic         o_wrb_gpr_write_enable_ESP, // Writeback general-purpose register write enable esp
    output logic [31: 0] o_wrb_idtr_write_base, // Writeback IDTR write base
    output logic         o_wrb_idtr_write_enable, // Enables writeback IDTR write
    output logic [15: 0] o_wrb_idtr_write_limit, // Writeback IDTR write limit
    output logic         o_wrb_seg_cs_write_enable, // Enables writeback segment chip select write
    output logic         o_wrb_seg_ds_write_enable, // Enables writeback segment ds write
    output logic         o_wrb_seg_es_write_enable, // Enables writeback segment es write
    output logic         o_wrb_seg_fs_write_enable, // Enables writeback segment fs write
    output logic         o_wrb_seg_gs_write_enable, // Enables writeback segment gs write
    output logic         o_wrb_seg_ss_write_enable, // Enables writeback segment ss write
    output logic [63: 0] o_wrb_seg_write_descriptor, // Writeback segment write descriptor
    output logic [15: 0] o_wrb_seg_write_selector, // Writeback segment write selector
    output logic [31: 0] o_wbu_ip_data, // Wbu instruction pointer data
    output logic         o_wbu_ip_enable, // Enables wbu instruction pointer
    input  logic [7: 0] i_gpr_write_enable_dword, // General-purpose register write enable dword
    output logic [7: 0] o_gpr_write_enable_dword, // General-purpose register write enable dword
    input  logic [7: 0][31: 0] i_gpr_write_data_dword, // General-purpose register write data dword
    output logic [7: 0][31: 0] o_gpr_write_data_dword, // General-purpose register write data dword
    input  logic [7: 0] i_gpr_write_enable_word, // General-purpose register write enable word
    output logic [7: 0] o_gpr_write_enable_word, // General-purpose register write enable word
    input  logic [7: 0][15: 0] i_gpr_write_data_word, // General-purpose register write data word
    output logic [7: 0][15: 0] o_gpr_write_data_word, // General-purpose register write data word
    input  logic [3: 0] i_gpr_write_enable_low, // General-purpose register write enable low
    output logic [3: 0] o_gpr_write_enable_low, // General-purpose register write enable low
    input  logic [3: 0][7: 0] i_gpr_write_data_low, // General-purpose register write data low
    output logic [3: 0][7: 0] o_gpr_write_data_low, // General-purpose register write data low
    input  logic [3: 0] i_gpr_write_enable_high, // General-purpose register write enable high
    output logic [3: 0] o_gpr_write_enable_high, // General-purpose register write enable high
    input  logic [3: 0][7: 0] i_gpr_write_data_high, // General-purpose register write data high
    output logic [3: 0][7: 0] o_gpr_write_data_high, // General-purpose register write data high
    input  logic  i_sr_msr_write_valid, // Indicates a valid sr MSR write transfer
    output logic  o_sr_msr_write_valid, // Indicates a valid sr MSR write transfer
    input  logic [31: 0] i_sr_msr_address, // Sr MSR address
    output logic [31: 0] o_sr_msr_address, // Sr MSR address
    input  logic [63: 0] i_sr_msr_wdata, // Sr MSR write data
    output logic [63: 0] o_sr_msr_wdata, // Sr MSR write data
    input  logic  i_sr_ldt_we, // Sr ldt write enable
    output logic  o_sr_ldt_we, // Sr ldt write enable
    input  logic [15: 0] i_sr_ldt_wdata, // Sr ldt write data
    output logic [15: 0] o_sr_ldt_wdata, // Sr ldt write data
    input  logic  i_sr_tr_sel_we, // Sr tr select write enable
    output logic  o_sr_tr_sel_we, // Sr tr select write enable
    input  logic [15: 0] i_sr_tr_sel_wdata, // Sr tr select write data
    output logic [15: 0] o_sr_tr_sel_wdata, // Sr tr select write data
    input  logic  i_sr_dr_we, // Sr debug register write enable
    output logic  o_sr_dr_we, // Sr debug register write enable
    input  logic [2: 0] i_sr_dr_widx, // Sr debug register widx
    output logic [2: 0] o_sr_dr_widx, // Sr debug register widx
    input  logic [31: 0] i_sr_dr_wdata, // Sr debug register write data
    output logic [31: 0] o_sr_dr_wdata, // Sr debug register write data
    input  logic  i_sr_testreg_we, // Sr testreg write enable
    output logic  o_sr_testreg_we, // Sr testreg write enable
    input  logic [2: 0] i_sr_testreg_widx, // Sr testreg widx
    output logic [2: 0] o_sr_testreg_widx, // Sr testreg widx
    input  logic [31: 0] i_sr_testreg_wdata, // Sr testreg write data
    output logic [31: 0] o_sr_testreg_wdata, // Sr testreg write data
    input  logic [7: 0] i_fpu_st_we, // Floating-point unit status write enable
    output logic [7: 0] o_fpu_st_we, // Floating-point unit status write enable
    input  logic [7: 0][79: 0] i_fpu_st_wdata, // Floating-point unit status write data
    output logic [7: 0][79: 0] o_fpu_st_wdata, // Floating-point unit status write data
    input  logic  i_fpu_fcw_we, // Floating-point unit fcw write enable
    output logic  o_fpu_fcw_we, // Floating-point unit fcw write enable
    input  logic [15: 0] i_fpu_fcw_wdata, // Floating-point unit fcw write data
    output logic [15: 0] o_fpu_fcw_wdata, // Floating-point unit fcw write data
    input  logic  i_fpu_fsw_we, // Floating-point unit fsw write enable
    output logic  o_fpu_fsw_we, // Floating-point unit fsw write enable
    input  logic [15: 0] i_fpu_fsw_wdata, // Floating-point unit fsw write data
    output logic [15: 0] o_fpu_fsw_wdata, // Floating-point unit fsw write data
    input  logic  i_fast_seg_valid, // Indicates a valid fast segment transfer
    input  logic [15: 0] i_fast_seg_cs_selector, // Fast segment chip select selector
    input  logic [15: 0] i_fast_seg_ss_selector, // Fast segment ss selector
    input  logic [63: 0] i_fast_seg_cs_descriptor, // Fast segment chip select descriptor
    input  logic [63: 0] i_fast_seg_ss_descriptor, // Fast segment ss descriptor
    output logic [15: 0] o_cs_selector, // Chip select selector
    output logic [63: 0] o_cs_descriptor, // Chip select descriptor
    output logic [15: 0] o_ss_selector, // Ss selector
    output logic [63: 0] o_ss_descriptor, // Ss descriptor
    input   logic          i_exu_write_kill, // Execution unit write kill
    input   logic          i_bus_exception_delivery, // Bus exception delivery
    input   logic          i_bus_valid, // Indicates a valid bus transfer
    output  logic          o_bus_valid, // Indicates a valid bus transfer
    input   logic          i_bus_we, // Bus write enable
    output  logic          o_bus_we, // Bus write enable
    input   logic [31: 0]  i_bus_addr, // Bus address
    output  logic [31: 0]  o_bus_addr, // Bus address
    input   logic [31: 0]  i_bus_wdata, // Bus write data
    output  logic [31: 0]  o_bus_wdata, // Bus write data
    input   logic          i_bus_io, // Bus I/O
    output  logic          o_bus_io, // Bus I/O
    input   logic [1: 0]   i_bus_size, // Bus size
    output  logic [1: 0]   o_bus_size, // Bus size
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    wire logic [63: 0]             eiu_cs_real_desc = {
        {i_eiu_cs_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        8'h9B,
        {4'h0, i_eiu_cs_selector[15: 12]}
    };
    wire logic                     eiu_cs_real_mode_valid = i_eiu_cs_valid & ~i_protected_mode;
    wire logic                     slu_seg_write_ds = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd3);
    wire logic                     slu_seg_write_es = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd0);
    wire logic                     slu_seg_write_fs = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd4);
    wire logic                     slu_seg_write_gs = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd5);
    wire logic                     slu_seg_write_is_cs = (i_slu_seg_write_index == 3'd1);
    wire logic                     slu_seg_write_ss = i_slu_seg_write_enable & (i_slu_seg_write_index == 3'd2);
    wire logic [31: 0]             wbu_cr_write_data = i_exu_cr_data;
    wire logic [15: 0]             wbu_seg_selector = i_slu_seg_write_enable ? i_slu_seg_write_selector :
                              eiu_cs_real_mode_valid ? i_eiu_cs_selector : i_exu_seg_selector;

    // Real-mode INT/IRET CS reload: base = selector<<4, limit = FFFFh, code access
    // Far RET/CALL through the SLU in real mode: the SLU only produces a protected-mode descriptor, so it is replaced here with
    // a real-mode hidden descriptor with base=sel<<4 (the EXU path for FAR_JMP already uses the same form).

    wire logic [63: 0]             slu_real_mode_desc = {
        {i_slu_seg_write_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        slu_seg_write_is_cs ? 8'h9B : 8'h93,
        {4'h0, i_slu_seg_write_selector[15: 12]}
    };
    // Shared pipeline predicates for real-mode CS writes and MISC uops.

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
    wire logic                     slu_seg_write_cs = i_slu_seg_write_enable & slu_seg_write_is_cs;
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
