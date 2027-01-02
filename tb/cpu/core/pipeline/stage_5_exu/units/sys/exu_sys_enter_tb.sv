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
//  File       : exu_sys_enter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_sys_enter differential test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_sys_enter differential test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_misc_system_reference.svh"

module exu_sys_enter_tb;
    logic enter_active_r;
    logic [31: 0] gpr_ebp;
    logic [31: 0] gpr_esp;
    logic load_pending_r;
    logic mem_op_complete_eff;
    logic mem_size_is_word;
    logic zf;
    exu_misc_system_effect_t actual;
    exu_misc_system_effect_t expected;

    exu_sys_enter u_dut (
        .i_enter_active_r      (enter_active_r),
        .i_gpr_ebp             (gpr_ebp),
        .i_gpr_esp             (gpr_esp),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_mem_size_is_word    (mem_size_is_word),
        .i_zf                  (zf),
        .o_effect              (actual)
    );
    exu_misc_system_reference u_reference (
        .i_agu_addr            ('0),
        .i_desc_lar_result     ('0),
        .i_desc_lsl_result     ('0),
        .i_desc_match          ('0),
        .i_desc_verr_ok        ('0),
        .i_desc_verw_ok        ('0),
        .i_dest_reg            ('0),
        .i_displacement        ('0),
        .i_enter_active_r      (enter_active_r),
        .i_far_call_pending_r  ('0),
        .i_far_ret_disp_adjust ('0),
        .i_far_ret_real        ('0),
        .i_fast_seg_allowed    ('0),
        .i_fx_restore          ('0),
        .i_has_disp            ('0),
        .i_cr0_data            ('0),
        .i_cr2_data            ('0),
        .i_cr3_data            ('0),
        .i_cr4_data            ('0),
        .i_eip                 ('0),
        .i_gdtr_base           ('0),
        .i_gdtr_limit          ('0),
        .i_gpr_eax             ('0),
        .i_gpr_ebp             (gpr_ebp),
        .i_gpr_ebx             ('0),
        .i_gpr_esp             (gpr_esp),
        .i_idtr_base           ('0),
        .i_idtr_limit          ('0),
        .i_of                  ('0),
        .i_immediate           (`MISC_SUB_ENTER),
        .i_ldt_selector_r      ('0),
        .i_load_pending_r      (load_pending_r),
        .i_mem_access          ('0),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_mem_size_is_word    (mem_size_is_word),
        .i_misc_load_pending_r ('0),
        .i_msr_access_fault    ('0),
        .i_msr_eax             ('0),
        .i_msr_sysenter_eip    ('0),
        .i_msr_sysenter_esp    ('0),
        .i_pmc_data            ('0),
        .i_rdpmc_access_fault  ('0),
        .i_rdtsc_access_fault  ('0),
        .i_src1_data           ('0),
        .i_src2_data           ('0),
        .i_tr_selector_r       ('0),
        .i_tsc_value           ('0),
        .i_segment_word        ('0),
        .i_dr_read_data        ('0),
        .i_testreg_read_data   ('0),
        .i_eee                 ('0),
        .i_fx_save_word        ('0),
        .i_zf                  (zf),
        .o_effect              (expected)
    );

    initial begin
        for (int k = 0; k < 16; k++) begin
            enter_active_r = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            gpr_ebp = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            gpr_esp = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            load_pending_r = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            mem_op_complete_eff = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            mem_size_is_word = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            zf = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            #1;
            if (actual !== expected) $fatal(1, "System effect mismatch");
        end
        $display("PASS exu_sys_enter_tb");
        $finish;
    end

endmodule
