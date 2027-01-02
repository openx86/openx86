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
//  File        : exu_system_integration_cases.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Check integrated system execution units
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

`include "exu_misc_system_effect.h.sv"

module exu_system_integration_cases (output logic done);
    logic [31: 0] i_agu_addr;
    logic [ 31: 0] i_desc_lar_result;
    logic [ 31: 0] i_desc_lsl_result;
    logic i_desc_match;
    logic i_desc_verr_ok;
    logic i_desc_verw_ok;
    logic [ 2: 0] i_dest_reg;
    logic [31: 0] i_displacement;
    logic i_enter_active_r;
    logic i_far_call_pending_r;
    logic [31: 0] i_far_ret_disp_adjust;
    logic i_far_ret_real;
    logic i_fast_seg_allowed;
    logic i_fx_restore;
    logic i_has_disp;
    logic [31: 0] i_cr0_data;
    logic [31: 0] i_cr2_data;
    logic [31: 0] i_cr3_data;
    logic [31: 0] i_cr4_data;
    logic [31: 0] i_eip;
    logic [31: 0] i_gdtr_base;
    logic [15: 0] i_gdtr_limit;
    logic [31: 0] i_gpr_eax;
    logic [31: 0] i_gpr_ebp;
    logic [31: 0] i_gpr_ebx;
    logic [31: 0] i_gpr_esp;
    logic [31: 0] i_idtr_base;
    logic [15: 0] i_idtr_limit;
    logic i_of;
    logic i_zf;
    logic [31: 0] i_immediate;
    logic [ 15: 0] i_ldt_selector_r;
    logic i_load_pending_r;
    logic i_mem_access;
    logic i_mem_op_complete_eff;
    logic i_mem_size_is_word;
    logic i_misc_load_pending_r;
    logic i_msr_access_fault;
    logic [ 31: 0] i_msr_eax;
    logic [ 31: 0] i_msr_sysenter_eip;
    logic [ 31: 0] i_msr_sysenter_esp;
    logic [63: 0] i_pmc_data;
    logic i_rdpmc_access_fault;
    logic i_rdtsc_access_fault;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_system_exec_i_dr_read_data;
    logic [ 2: 0] i_system_exec_i_eee;
    logic [31: 0] i_system_exec_i_fx_save_word;
    logic [31: 0] i_system_exec_i_segment_word;
    logic [31: 0] i_system_exec_i_testreg_read_data;
    logic [ 15: 0] i_tr_selector_r;
    logic [ 63: 0] i_tsc_value;
    exu_misc_system_effect_t o_misc_system_effect;
    logic [31: 0] a;
    logic [31: 0] b;
    logic [31: 0] imm;
    logic [31: 0] calc;
    logic [31: 0] rhs;
    logic [32: 0] wide;
    logic [4: 0] flags;
    logic [4: 0] count;
    logic [1: 0] size;
    logic sel;

    exu_system_integration_test_adapter u_dut (
        .i_agu_addr                        (i_agu_addr),
        .i_desc_lar_result                 (i_desc_lar_result),
        .i_desc_lsl_result                 (i_desc_lsl_result),
        .i_desc_match                      (i_desc_match),
        .i_desc_verr_ok                    (i_desc_verr_ok),
        .i_desc_verw_ok                    (i_desc_verw_ok),
        .i_dest_reg                        (i_dest_reg),
        .i_displacement                    (i_displacement),
        .i_enter_active_r                  (i_enter_active_r),
        .i_far_call_pending_r              (i_far_call_pending_r),
        .i_far_ret_disp_adjust             (i_far_ret_disp_adjust),
        .i_far_ret_real                    (i_far_ret_real),
        .i_fast_seg_allowed                (i_fast_seg_allowed),
        .i_fx_restore                      (i_fx_restore),
        .i_has_disp                        (i_has_disp),
        .i_cr0_data                        (i_cr0_data),
        .i_cr2_data                        (i_cr2_data),
        .i_cr3_data                        (i_cr3_data),
        .i_cr4_data                        (i_cr4_data),
        .i_eip                             (i_eip),
        .i_gdtr_base                       (i_gdtr_base),
        .i_gdtr_limit                      (i_gdtr_limit),
        .i_gpr_eax                         (i_gpr_eax),
        .i_gpr_ebp                         (i_gpr_ebp),
        .i_gpr_ebx                         (i_gpr_ebx),
        .i_gpr_esp                         (i_gpr_esp),
        .i_idtr_base                       (i_idtr_base),
        .i_idtr_limit                      (i_idtr_limit),
        .i_of                              (i_of),
        .i_zf                              (i_zf),
        .i_immediate                       (i_immediate),
        .i_ldt_selector_r                  (i_ldt_selector_r),
        .i_load_pending_r                  (i_load_pending_r),
        .i_mem_access                      (i_mem_access),
        .i_mem_op_complete_eff             (i_mem_op_complete_eff),
        .i_mem_size_is_word                (i_mem_size_is_word),
        .i_misc_load_pending_r             (i_misc_load_pending_r),
        .i_msr_access_fault                (i_msr_access_fault),
        .i_msr_eax                         (i_msr_eax),
        .i_msr_sysenter_eip                (i_msr_sysenter_eip),
        .i_msr_sysenter_esp                (i_msr_sysenter_esp),
        .i_pmc_data                        (i_pmc_data),
        .i_rdpmc_access_fault              (i_rdpmc_access_fault),
        .i_rdtsc_access_fault              (i_rdtsc_access_fault),
        .i_src1_data                       (i_src1_data),
        .i_src2_data                       (i_src2_data),
        .i_system_exec_i_dr_read_data      (i_system_exec_i_dr_read_data),
        .i_system_exec_i_eee               (i_system_exec_i_eee),
        .i_system_exec_i_fx_save_word      (i_system_exec_i_fx_save_word),
        .i_system_exec_i_segment_word      (i_system_exec_i_segment_word),
        .i_system_exec_i_testreg_read_data (i_system_exec_i_testreg_read_data),
        .i_tr_selector_r                   (i_tr_selector_r),
        .i_tsc_value                       (i_tsc_value),
        .o_misc_system_effect              (o_misc_system_effect)
    );

    initial begin
        done = 1'b0;
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            rhs = sel ? imm : b;
            i_agu_addr = '0;
            i_desc_lar_result = '0;
            i_desc_lsl_result = '0;
            i_desc_match = '0;
            i_desc_verr_ok = '0;
            i_desc_verw_ok = '0;
            i_dest_reg = '0;
            i_displacement = imm;
            i_enter_active_r = '0;
            i_far_call_pending_r = '0;
            i_far_ret_disp_adjust = '0;
            i_far_ret_real = '0;
            i_fast_seg_allowed = '0;
            i_fx_restore = '0;
            i_has_disp = '0;
            i_cr0_data = '0;
            i_cr2_data = '0;
            i_cr3_data = '0;
            i_cr4_data = '0;
            i_eip = '0;
            i_gdtr_base = '0;
            i_gdtr_limit = '0;
            i_gpr_eax = '0;
            i_gpr_ebp = '0;
            i_gpr_ebx = '0;
            i_gpr_esp = '0;
            i_idtr_base = '0;
            i_idtr_limit = '0;
            i_of = flags[4];
            i_zf = flags[3];
            i_immediate = imm;
            i_ldt_selector_r = '0;
            i_load_pending_r = '0;
            i_mem_access = '0;
            i_mem_op_complete_eff = '0;
            i_mem_size_is_word = '0;
            i_misc_load_pending_r = '0;
            i_msr_access_fault = '0;
            i_msr_eax = '0;
            i_msr_sysenter_eip = '0;
            i_msr_sysenter_esp = '0;
            i_pmc_data = '0;
            i_rdpmc_access_fault = '0;
            i_rdtsc_access_fault = '0;
            i_src1_data = a;
            i_src2_data = b;
            i_system_exec_i_dr_read_data = '0;
            i_system_exec_i_eee = '0;
            i_system_exec_i_fx_save_word = '0;
            i_system_exec_i_segment_word = '0;
            i_system_exec_i_testreg_read_data = '0;
            i_tr_selector_r = '0;
            i_tsc_value = '0;
            #1;
                i_zf = flags[3];
                i_cr0_data = a;
                case (i % 4)
                    0: i_immediate[7: 0] = `MISC_SUB_CLTS;
                    1: i_immediate[7: 0] = `MISC_SUB_SMSW;
                    2: i_immediate[7: 0] = `MISC_SUB_UD;
                    default: i_immediate[7: 0] = 8'hff;
                endcase
                #1;
                begin
                    exu_misc_system_effect_t expected;
                    expected = '0;
                    expected.new_zf = i_zf;
                    case (i % 4)
                        0: begin expected.cr_we = 1'b1; expected.cr_data = a & ~32'h8; end
                        1: begin expected.tmp_result = {16'd0, a[15: 0]}; expected.write_gpr = 1'b1; end
                        2: expected.exc_ud_valid = 1'b1;
                        default: ;
                    endcase
                    if (o_misc_system_effect !== expected) $fatal(1, "System dispatch mismatch at %0d", i);
                end
        end
        done = 1'b1;
    end

endmodule
