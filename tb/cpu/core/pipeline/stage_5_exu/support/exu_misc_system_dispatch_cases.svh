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
//  File        : exu_misc_system_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : System dispatch differential test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_misc_system_effect.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_misc_system_reference.svh"

module exu_misc_system_dispatch_cases (output logic done);
    initial done = 1'b0;
    logic [31: 0]   i_agu_addr;
    logic [ 31: 0]  i_desc_lar_result;
    logic [ 31: 0]  i_desc_lsl_result;
    logic           i_desc_match;
    logic           i_desc_verr_ok;
    logic           i_desc_verw_ok;
    logic [ 2: 0]   i_dest_reg;
    logic [31: 0]   i_displacement;
    logic           i_enter_active_r;
    logic           i_far_call_pending_r;
    logic [31: 0]   i_far_ret_disp_adjust;
    logic           i_far_ret_real;
    logic           i_fast_seg_allowed;
    logic           i_fx_restore;
    logic           i_has_disp;
    logic [31: 0]   i_cr0_data;
    logic [31: 0]   i_cr2_data;
    logic [31: 0]   i_cr3_data;
    logic [31: 0]   i_cr4_data;
    logic [31: 0]   i_eip;
    logic [31: 0]   i_gdtr_base;
    logic [15: 0]   i_gdtr_limit;
    logic [31: 0]   i_gpr_eax;
    logic [31: 0]   i_gpr_ebp;
    logic [31: 0]   i_gpr_ebx;
    logic [31: 0]   i_gpr_esp;
    logic [31: 0]   i_idtr_base;
    logic [15: 0]   i_idtr_limit;
    logic           i_of;
    logic [31: 0]   i_immediate;
    logic [ 15: 0]  i_ldt_selector_r;
    logic           i_load_pending_r;
    logic           i_mem_access;
    logic           i_mem_op_complete_eff;
    logic           i_mem_size_is_word;
    logic           i_misc_load_pending_r;
    logic           i_msr_access_fault;
    logic [ 31: 0]  i_msr_eax;
    logic [ 31: 0]  i_msr_sysenter_eip;
    logic [ 31: 0]  i_msr_sysenter_esp;
    logic [63: 0]   i_pmc_data;
    logic           i_rdpmc_access_fault;
    logic           i_rdtsc_access_fault;
    logic [31: 0]   i_src1_data;
    logic [31: 0]   i_src2_data;
    logic [ 15: 0]  i_tr_selector_r;
    logic [ 63: 0]  i_tsc_value;
    logic [31: 0]   i_segment_word;
    logic [31: 0]   i_dr_read_data;
    logic [31: 0]   i_testreg_read_data;
    logic [ 2: 0]   i_eee;
    logic [31: 0]   i_fx_save_word;
    logic           i_zf;
    exu_misc_system_effect_t actual;
    exu_misc_system_effect_t expected;

    exu_misc_system_dispatch_test_adapter u_dut (
        .o_effect (actual),
        .*
    );
    exu_misc_system_reference u_reference (
        .o_effect (expected),
        .*
    );

    initial begin
        for (int n = 0; n < 512; n++) begin
            i_agu_addr = $bits(i_agu_addr)'({$urandom, $urandom});
            i_desc_lar_result = $bits(i_desc_lar_result)'({$urandom, $urandom});
            i_desc_lsl_result = $bits(i_desc_lsl_result)'({$urandom, $urandom});
            i_desc_match = $bits(i_desc_match)'({$urandom, $urandom});
            i_desc_verr_ok = $bits(i_desc_verr_ok)'({$urandom, $urandom});
            i_desc_verw_ok = $bits(i_desc_verw_ok)'({$urandom, $urandom});
            i_dest_reg = $bits(i_dest_reg)'({$urandom, $urandom});
            i_displacement = $bits(i_displacement)'({$urandom, $urandom});
            i_enter_active_r = $bits(i_enter_active_r)'({$urandom, $urandom});
            i_far_call_pending_r = $bits(i_far_call_pending_r)'({$urandom, $urandom});
            i_far_ret_disp_adjust = $bits(i_far_ret_disp_adjust)'({$urandom, $urandom});
            i_far_ret_real = $bits(i_far_ret_real)'({$urandom, $urandom});
            i_fast_seg_allowed = $bits(i_fast_seg_allowed)'({$urandom, $urandom});
            i_fx_restore = $bits(i_fx_restore)'({$urandom, $urandom});
            i_has_disp = $bits(i_has_disp)'({$urandom, $urandom});
            i_cr0_data = $bits(i_cr0_data)'({$urandom, $urandom});
            i_cr2_data = $bits(i_cr2_data)'({$urandom, $urandom});
            i_cr3_data = $bits(i_cr3_data)'({$urandom, $urandom});
            i_cr4_data = $bits(i_cr4_data)'({$urandom, $urandom});
            i_eip = $bits(i_eip)'({$urandom, $urandom});
            i_gdtr_base = $bits(i_gdtr_base)'({$urandom, $urandom});
            i_gdtr_limit = $bits(i_gdtr_limit)'({$urandom, $urandom});
            i_gpr_eax = $bits(i_gpr_eax)'({$urandom, $urandom});
            i_gpr_ebp = $bits(i_gpr_ebp)'({$urandom, $urandom});
            i_gpr_ebx = $bits(i_gpr_ebx)'({$urandom, $urandom});
            i_gpr_esp = $bits(i_gpr_esp)'({$urandom, $urandom});
            i_idtr_base = $bits(i_idtr_base)'({$urandom, $urandom});
            i_idtr_limit = $bits(i_idtr_limit)'({$urandom, $urandom});
            i_of = $bits(i_of)'({$urandom, $urandom});
            i_immediate = {24'd0, n[7: 0]};
            i_ldt_selector_r = $bits(i_ldt_selector_r)'({$urandom, $urandom});
            i_load_pending_r = $bits(i_load_pending_r)'({$urandom, $urandom});
            i_mem_access = $bits(i_mem_access)'({$urandom, $urandom});
            i_mem_op_complete_eff = $bits(i_mem_op_complete_eff)'({$urandom, $urandom});
            i_mem_size_is_word = $bits(i_mem_size_is_word)'({$urandom, $urandom});
            i_misc_load_pending_r = $bits(i_misc_load_pending_r)'({$urandom, $urandom});
            i_msr_access_fault = $bits(i_msr_access_fault)'({$urandom, $urandom});
            i_msr_eax = $bits(i_msr_eax)'({$urandom, $urandom});
            i_msr_sysenter_eip = $bits(i_msr_sysenter_eip)'({$urandom, $urandom});
            i_msr_sysenter_esp = $bits(i_msr_sysenter_esp)'({$urandom, $urandom});
            i_pmc_data = $bits(i_pmc_data)'({$urandom, $urandom});
            i_rdpmc_access_fault = $bits(i_rdpmc_access_fault)'({$urandom, $urandom});
            i_rdtsc_access_fault = $bits(i_rdtsc_access_fault)'({$urandom, $urandom});
            i_src1_data = $bits(i_src1_data)'({$urandom, $urandom});
            i_src2_data = $bits(i_src2_data)'({$urandom, $urandom});
            i_tr_selector_r = $bits(i_tr_selector_r)'({$urandom, $urandom});
            i_tsc_value = $bits(i_tsc_value)'({$urandom, $urandom});
            i_segment_word = $bits(i_segment_word)'({$urandom, $urandom});
            i_dr_read_data = $bits(i_dr_read_data)'({$urandom, $urandom});
            i_testreg_read_data = $bits(i_testreg_read_data)'({$urandom, $urandom});
            i_eee = $bits(i_eee)'({$urandom, $urandom});
            i_fx_save_word = $bits(i_fx_save_word)'({$urandom, $urandom});
            i_zf = $bits(i_zf)'({$urandom, $urandom});
            #1;
            if (actual !== expected) $fatal(1, "System dispatch mismatch at %0d", n);
        end
        $display("PASS exu_misc_system_dispatch_tb");
        done = 1'b1;
    end
endmodule
