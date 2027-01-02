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
//  File       : exu_sys_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_sys result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_sys_tb;
    logic [7: 0]             i_subcode;
    logic                    i_zf;
    logic [31: 0]            i_agu_addr;
    logic                    i_mem_op_complete_eff;
    logic                    i_misc_load_pending_r;
    logic [31: 0]            i_gdtr_base;
    logic [15: 0]            i_gdtr_limit;
    logic [31: 0]            i_idtr_base;
    logic [15: 0]            i_idtr_limit;
    logic [31: 0]            i_cr0_data;
    logic [31: 0]            i_src2_data;
    logic [31: 0]            i_gpr_ebp;
    logic                    i_load_pending_r;
    logic                    i_mem_size_is_word;
    logic [2: 0]             i_dest_reg;
    logic [31: 0]            i_cr2_data;
    logic [31: 0]            i_cr3_data;
    logic [31: 0]            i_cr4_data;
    logic [2: 0]             i_eee;
    logic [31: 0]            i_immediate;
    logic [31: 0]            i_src1_data;
    logic [31: 0]            i_displacement;
    logic                    i_has_disp;
    logic [31: 0]            i_eip;
    logic                    i_of;
    logic                    i_mem_access;
    logic [31: 0]            i_segment_word;
    logic [31: 0]            i_gpr_esp;
    logic [31: 0]            i_gpr_eax;
    logic [31: 0]            i_gpr_ebx;
    logic                    i_enter_active_r;
    logic                    i_far_call_pending_r;
    logic [31: 0]            i_far_ret_disp_adjust;
    logic                    i_far_ret_real;
    logic                    i_desc_verr_ok;
    logic                    i_desc_verw_ok;
    logic [31: 0]            i_desc_lar_result;
    logic                    i_desc_match;
    logic [31: 0]            i_desc_lsl_result;
    logic                    i_rdtsc_access_fault;
    logic [63: 0]            i_tsc_value;
    logic                    i_msr_access_fault;
    logic [31: 0]            i_msr_eax;
    logic [63: 0]            i_pmc_data;
    logic                    i_rdpmc_access_fault;
    logic [15: 0]            i_sr_ldt_selector;
    logic [15: 0]            i_sr_tr_selector;
    logic [31: 0]            i_dr_read_data;
    logic [31: 0]            i_testreg_read_data;
    logic                    i_fast_seg_allowed;
    logic [31: 0]            i_msr_sysenter_eip;
    logic [31: 0]            i_msr_sysenter_esp;
    logic                    i_fx_restore;
    logic [31: 0]            i_fx_save_word;
    exu_misc_system_effect_t o_effect;

    exu_sys dut (
        .i_subcode          (i_subcode),
        .i_zf               (i_zf),
        .i_agu_addr         (i_agu_addr),
        .i_mem_op_complete_eff (i_mem_op_complete_eff),
        .i_misc_load_pending_r (i_misc_load_pending_r),
        .i_gdtr_base        (i_gdtr_base),
        .i_gdtr_limit       (i_gdtr_limit),
        .i_idtr_base        (i_idtr_base),
        .i_idtr_limit       (i_idtr_limit),
        .i_cr0_data         (i_cr0_data),
        .i_src2_data        (i_src2_data),
        .i_gpr_ebp          (i_gpr_ebp),
        .i_load_pending_r   (i_load_pending_r),
        .i_mem_size_is_word (i_mem_size_is_word),
        .i_dest_reg         (i_dest_reg),
        .i_cr2_data         (i_cr2_data),
        .i_cr3_data         (i_cr3_data),
        .i_cr4_data         (i_cr4_data),
        .i_eee              (i_eee),
        .i_immediate        (i_immediate),
        .i_src1_data        (i_src1_data),
        .i_displacement     (i_displacement),
        .i_has_disp         (i_has_disp),
        .i_eip              (i_eip),
        .i_of               (i_of),
        .i_mem_access       (i_mem_access),
        .i_segment_word     (i_segment_word),
        .i_gpr_esp          (i_gpr_esp),
        .i_gpr_eax          (i_gpr_eax),
        .i_gpr_ebx          (i_gpr_ebx),
        .i_enter_active_r   (i_enter_active_r),
        .i_far_call_pending_r (i_far_call_pending_r),
        .i_far_ret_disp_adjust (i_far_ret_disp_adjust),
        .i_far_ret_real     (i_far_ret_real),
        .i_desc_verr_ok     (i_desc_verr_ok),
        .i_desc_verw_ok     (i_desc_verw_ok),
        .i_desc_lar_result  (i_desc_lar_result),
        .i_desc_match       (i_desc_match),
        .i_desc_lsl_result  (i_desc_lsl_result),
        .i_rdtsc_access_fault (i_rdtsc_access_fault),
        .i_tsc_value        (i_tsc_value),
        .i_msr_access_fault (i_msr_access_fault),
        .i_msr_eax          (i_msr_eax),
        .i_pmc_data         (i_pmc_data),
        .i_rdpmc_access_fault (i_rdpmc_access_fault),
        .i_sr_ldt_selector  (i_sr_ldt_selector),
        .i_sr_tr_selector   (i_sr_tr_selector),
        .i_dr_read_data     (i_dr_read_data),
        .i_testreg_read_data (i_testreg_read_data),
        .i_fast_seg_allowed (i_fast_seg_allowed),
        .i_msr_sysenter_eip (i_msr_sysenter_eip),
        .i_msr_sysenter_esp (i_msr_sysenter_esp),
        .i_fx_restore       (i_fx_restore),
        .i_fx_save_word     (i_fx_save_word),
        .o_effect           (o_effect)
    );

    initial begin
        i_subcode = '0;
        i_zf = '0;
        i_agu_addr = '0;
        i_mem_op_complete_eff = '0;
        i_misc_load_pending_r = '0;
        i_gdtr_base = '0;
        i_gdtr_limit = '0;
        i_idtr_base = '0;
        i_idtr_limit = '0;
        i_cr0_data = '0;
        i_src2_data = '0;
        i_gpr_ebp = '0;
        i_load_pending_r = '0;
        i_mem_size_is_word = '0;
        i_dest_reg = '0;
        i_cr2_data = '0;
        i_cr3_data = '0;
        i_cr4_data = '0;
        i_eee = '0;
        i_immediate = '0;
        i_src1_data = '0;
        i_displacement = '0;
        i_has_disp = '0;
        i_eip = '0;
        i_of = '0;
        i_mem_access = '0;
        i_segment_word = '0;
        i_gpr_esp = '0;
        i_gpr_eax = '0;
        i_gpr_ebx = '0;
        i_enter_active_r = '0;
        i_far_call_pending_r = '0;
        i_far_ret_disp_adjust = '0;
        i_far_ret_real = '0;
        i_desc_verr_ok = '0;
        i_desc_verw_ok = '0;
        i_desc_lar_result = '0;
        i_desc_match = '0;
        i_desc_lsl_result = '0;
        i_rdtsc_access_fault = '0;
        i_tsc_value = '0;
        i_msr_access_fault = '0;
        i_msr_eax = '0;
        i_pmc_data = '0;
        i_rdpmc_access_fault = '0;
        i_sr_ldt_selector = '0;
        i_sr_tr_selector = '0;
        i_dr_read_data = '0;
        i_testreg_read_data = '0;
        i_fast_seg_allowed = '0;
        i_msr_sysenter_eip = '0;
        i_msr_sysenter_esp = '0;
        i_fx_restore = '0;
        i_fx_save_word = '0;
        i_subcode = `MISC_SUB_UD; i_zf = 1;
        #1;
        if (!(o_effect.exc_ud_valid && o_effect.new_zf)) $fatal(1, "exu_sys selection mismatch");
        i_subcode = 8'hff;
        #1;
        if (!(!o_effect.exc_ud_valid && o_effect.new_zf)) $fatal(1, "exu_sys selection mismatch");
        $display("exu_sys_tb PASS");
        $finish;
    end
endmodule
