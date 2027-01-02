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
//  File       : exu_sys_far_jmp_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_sys_far_jmp differential test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_sys_far_jmp differential test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_misc_system_reference.svh"

module exu_sys_far_jmp_tb;
    logic [31: 0] agu_addr;
    logic [31: 0] displacement;
    logic [31: 0] cr0_data;
    logic [31: 0] immediate;
    logic mem_access;
    logic misc_load_pending_r;
    logic zf;
    exu_misc_system_effect_t actual;
    exu_misc_system_effect_t expected;

    exu_sys_far_jmp u_dut (
        .i_agu_addr            (agu_addr),
        .i_displacement        (displacement),
        .i_cr0_data            (cr0_data),
        .i_immediate           (immediate),
        .i_mem_access          (mem_access),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (zf),
        .o_effect              (actual)
    );
    exu_misc_system_reference u_reference (
        .i_agu_addr            (agu_addr),
        .i_desc_lar_result     ('0),
        .i_desc_lsl_result     ('0),
        .i_desc_match          ('0),
        .i_desc_verr_ok        ('0),
        .i_desc_verw_ok        ('0),
        .i_dest_reg            ('0),
        .i_displacement        (displacement),
        .i_enter_active_r      ('0),
        .i_far_call_pending_r  ('0),
        .i_far_ret_disp_adjust ('0),
        .i_far_ret_real        ('0),
        .i_fast_seg_allowed    ('0),
        .i_fx_restore          ('0),
        .i_has_disp            ('0),
        .i_cr0_data            (cr0_data),
        .i_cr2_data            ('0),
        .i_cr3_data            ('0),
        .i_cr4_data            ('0),
        .i_eip                 ('0),
        .i_gdtr_base           ('0),
        .i_gdtr_limit          ('0),
        .i_gpr_eax             ('0),
        .i_gpr_ebp             ('0),
        .i_gpr_ebx             ('0),
        .i_gpr_esp             ('0),
        .i_idtr_base           ('0),
        .i_idtr_limit          ('0),
        .i_of                  ('0),
        .i_immediate           (`MISC_SUB_FAR_JMP),
        .i_ldt_selector_r      ('0),
        .i_load_pending_r      ('0),
        .i_mem_access          (mem_access),
        .i_mem_op_complete_eff ('0),
        .i_mem_size_is_word    ('0),
        .i_misc_load_pending_r (misc_load_pending_r),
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
            agu_addr = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            displacement = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            cr0_data = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            immediate = 32'(`MISC_SUB_FAR_JMP);
            mem_access = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            misc_load_pending_r = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            zf = (k == 0) ? '0 : (32'h9e37_79b9 * k);
            #1;
            if (actual !== expected) $fatal(1, "System effect mismatch");
        end
        $display("PASS exu_sys_far_jmp_tb");
        $finish;
    end

endmodule
