`ifndef EXU_MISC_SYSTEM_REFERENCE_SVH
`define EXU_MISC_SYSTEM_REFERENCE_SVH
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
//  File        : exu_misc_system_reference.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Pre-split system execution reference for differential tests
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_misc_system_reference (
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
    input  logic                    [15: 0] i_tr_selector_r,
    input  logic                    [63: 0] i_tsc_value,
    input  logic                    [31: 0] i_segment_word,
    input  logic                    [31: 0] i_dr_read_data,
    input  logic                    [31: 0] i_testreg_read_data,
    input  logic                    [2: 0]  i_eee,
    input  logic                    [31: 0] i_fx_save_word,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect = '0;
        o_effect.new_zf = i_zf;
        case (i_immediate[7: 0])
            `MISC_SUB_INVD: begin
                // No on-chip cache: INVD is an architectural no-op.
            end
            `MISC_SUB_WBINVD: begin
                // No on-chip cache: WBINVD is an architectural no-op.
            end
            `MISC_SUB_INVLPG: begin
                // 0F 01 /7 (mod!=11): invalidate the TLB entry for
                // the operand's linear page. i_agu_addr carries the
                // full base+index+disp effective address.
                o_effect.invlpg_cmd    = 1'b1;
                o_effect.invlpg_linear = i_agu_addr;
            end
            `MISC_SUB_LGDT: begin
                if (~i_misc_load_pending_r & ~i_mem_op_complete_eff) begin
                    o_effect.mem_address      = i_agu_addr;
                    o_effect.mem_valid        = 1'b1;
                    o_effect.mem_write_enable = 1'b0;
                end
            end
            `MISC_SUB_LIDT: begin
                if (~i_misc_load_pending_r & ~i_mem_op_complete_eff) begin
                    o_effect.mem_address      = i_agu_addr;
                    o_effect.mem_valid        = 1'b1;
                    o_effect.mem_write_enable = 1'b0;
                end
            end
            `MISC_SUB_SGDT: begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = 1'b1;
                o_effect.mem_write_enable = 1'b1;
                o_effect.mem_write_data   = {i_gdtr_base[15: 0], i_gdtr_limit};
            end
            `MISC_SUB_SIDT: begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = 1'b1;
                o_effect.mem_write_enable = 1'b1;
                o_effect.mem_write_data   = {i_idtr_base[15: 0], i_idtr_limit};
            end
            `MISC_SUB_LMSW: begin
                o_effect.cr_we    = 1'b1;
                o_effect.cr_index = 3'd0;
                o_effect.cr_data  = (i_cr0_data & 32'hffff_fff0) |
                           {28'h0, i_src2_data[3: 0]} | {31'h0, i_cr0_data[0]};
            end
            `MISC_SUB_CLTS: begin
                o_effect.cr_we    = 1'b1;
                o_effect.cr_index = 3'd0;
                o_effect.cr_data  = i_cr0_data & ~32'h0000_0008;
            end
            `MISC_SUB_SMSW: begin
                o_effect.tmp_result = {16'h0, i_cr0_data[15: 0]};
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_LEAVE: begin
                // ESP := EBP; POP EBP (pop 2 bytes in 16-bit mode, 4 bytes in 32-bit mode)
                o_effect.tmp_result       = i_gpr_ebp +
                                   ((i_mem_size_is_word) ? 32'd2 : 32'd4);
                o_effect.write_gpr        = 1'b0;
                o_effect.mem_address      = i_gpr_ebp;
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b0;
            end
            `MISC_SUB_MOV_CR: begin
                o_effect.cr_we    = 1'b1;
                o_effect.cr_index = i_dest_reg;
                o_effect.cr_data  = i_src2_data;
            end
            `MISC_SUB_MOV_FROM_CR: begin
                unique case (i_eee[2: 0])
                    3'd0: o_effect.tmp_result = i_cr0_data;
                    3'd2: o_effect.tmp_result = i_cr2_data;
                    3'd3: o_effect.tmp_result = i_cr3_data;
                    3'd4: o_effect.tmp_result = i_cr4_data;
                    default: o_effect.tmp_result = 32'h0;
                endcase
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_IN: begin
                o_effect.data_io_access   = 1'b1;
                // [31]=DX port via src1; else imm8 port in [15:8]
                o_effect.mem_address      = i_immediate[31] ?
                                   {16'h0, i_src1_data[15: 0]} :
                                   {24'h0, i_immediate[15: 8]};
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b0;
            end
            `MISC_SUB_OUT: begin
                o_effect.data_io_access = 1'b1;
                o_effect.mem_address    = i_immediate[31] ?
                                   {16'h0, i_src1_data[15: 0]} :
                                   {24'h0, i_immediate[15: 8]};
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b1;
                o_effect.mem_write_data   = i_src2_data;
            end
            `MISC_SUB_INT: begin
                o_effect.software_int_valid  = !i_immediate[31] || i_of;
                o_effect.software_int_vector = i_immediate[15: 8];
                // Return EIP from decode (insn_eip+len); fall back to i_eip
                o_effect.software_int_eip    = i_has_disp ? i_displacement : i_eip;
            end
            `MISC_SUB_IRET: begin
                o_effect.iret_valid = 1'b1;
            end
            `MISC_SUB_MOV_SEG: begin
                o_effect.seg_load_target_index = i_immediate[10: 8];
                if (i_mem_access) begin
                    if (~i_misc_load_pending_r) begin
                        o_effect.mem_address      = i_agu_addr;
                        o_effect.mem_valid        = 1'b1;
                        o_effect.mem_write_enable = 1'b0;
                    end
                end else begin
                    o_effect.seg_load_valid        = 1'b1;
                    o_effect.seg_load_op_type      = 2'b00;
                    o_effect.seg_load_selector     = i_src2_data[15: 0];
                    o_effect.mov_seg_real_enable   = 1'b1;
                    o_effect.mov_seg_real_index    = i_immediate[10: 8];
                    o_effect.mov_seg_real_selector = i_src2_data[15: 0];
                end
            end
            `MISC_SUB_STORE_SEG: begin
                // 8C: store Sreg selector to r/m
                o_effect.mem_write_data = i_segment_word;
                if (i_mem_access) begin
                    o_effect.mem_address      = i_agu_addr;
                    o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                    o_effect.mem_write_enable = 1'b1;
                end else begin
                    o_effect.tmp_result = o_effect.mem_write_data;
                    o_effect.write_gpr  = 1'b1;
                end
            end
            `MISC_SUB_PUSH_SEG: begin
                // 06/0E/16/1E: PUSH Sreg (16-bit stack in real mode)
                o_effect.mem_write_data = i_segment_word;
                o_effect.mem_address      = (i_mem_size_is_word) ?
                                   {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                   (i_gpr_esp - 32'd4);
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b1;
                o_effect.tmp_result       = o_effect.mem_address;
                o_effect.write_gpr        = 1'b0; // ESP on mem_done
            end
            `MISC_SUB_POP_SEG: begin
                // 07/17/1F: POP Sreg — same issue gating as UOP_POP
                o_effect.mem_address      = i_gpr_esp;
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b0;
            end
            `MISC_SUB_XLAT: begin
                // D7: AL := [DS:BX+AL]
                o_effect.mem_address      = i_gpr_ebx + {24'h0, i_gpr_eax[ 7: 0]};
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b0;
            end
            `MISC_SUB_ENTER: begin
                // C8 first beat: push EBP; subsequent beats advance via the always_ff FSM
                if (~i_enter_active_r) begin
                    o_effect.mem_address      = (i_mem_size_is_word) ?
                                       {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                       (i_gpr_esp - 32'd4);
                    o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                    o_effect.mem_write_enable = 1'b1;
                    o_effect.mem_write_data   = i_gpr_ebp;
                end
            end
            `MISC_SUB_FAR_JMP: begin
                o_effect.seg_load_op_type = 2'b01;
                if (i_mem_access) begin
                    if (~i_misc_load_pending_r) begin
                        o_effect.mem_address      = i_agu_addr;
                        o_effect.mem_valid        = 1'b1;
                        o_effect.mem_write_enable = 1'b0;
                    end
                end else begin
                    o_effect.seg_load_valid        = 1'b1;
                    o_effect.seg_load_far_offset   = i_displacement;
                    o_effect.seg_load_far_selector = i_immediate[23: 8];
                    // Real-mode far JMP writes CS:EIP here. After PE=1 the
                    // segment_load_unit owns CS+EIP (descriptor load).
                    if (~i_cr0_data[0]) begin
                        o_effect.mov_seg_real_enable   = 1'b1;
                        o_effect.mov_seg_real_index    = `sreg_index_CS;
                        o_effect.mov_seg_real_selector = i_immediate[23: 8];
                        o_effect.write_ip              = 1'b1;
                        o_effect.ip_data               = i_displacement;
                    end
                end
            end
            `MISC_SUB_FAR_CALL: begin
                if (i_mem_access && !i_misc_load_pending_r && !i_far_call_pending_r) begin
                    o_effect.mem_address = i_agu_addr;
                    o_effect.mem_valid   = 1'b1;
                end
            end
            `MISC_SUB_FAR_RET: begin
                if (i_far_ret_real) begin
                    o_effect.mem_address = {16'h0, i_gpr_esp[15: 0]};
                    o_effect.mem_valid   = 1'b1;
                end else begin
                    o_effect.seg_load_valid        = 1'b1;
                    o_effect.seg_load_op_type      = 2'b11;
                    o_effect.seg_load_far_offset   = i_gpr_esp;
                    o_effect.far_ret_new_esp       = i_gpr_esp + i_far_ret_disp_adjust + 32'd8;
                    o_effect.far_ret_new_esp_valid = 1'b1;
                end
            end
            `MISC_SUB_LDS, `MISC_SUB_LES, `MISC_SUB_LFS,
                        `MISC_SUB_LGS, `MISC_SUB_LSS: begin
                if (~i_misc_load_pending_r) begin
                    o_effect.mem_address      = i_agu_addr;
                    o_effect.mem_valid        = 1'b1;
                    o_effect.mem_write_enable = 1'b0;
                end
            end
            `MISC_SUB_LLDT: begin
                o_effect.ldt_we    = 1'b1;
                o_effect.ldt_wdata = i_src1_data[15: 0];
            end
            `MISC_SUB_LTR: begin
                o_effect.tr_sel_we    = 1'b1;
                o_effect.tr_sel_wdata = i_src1_data[15: 0];
            end
            `MISC_SUB_ARPL: begin
                if (i_src1_data[1: 0] < i_src2_data[1: 0]) begin
                    o_effect.tmp_result = {i_src1_data[31: 16], i_src1_data[15: 2], i_src2_data[1: 0]};
                    o_effect.new_zf     = 1'b1;
                end else begin
                    o_effect.tmp_result = i_src1_data;
                    o_effect.new_zf     = 1'b0;
                end
                o_effect.write_gpr   = 1'b1;
                o_effect.write_flags = 1'b1;
            end
            `MISC_SUB_VERR: begin
                o_effect.write_flags = 1'b1;
                o_effect.new_zf      = i_desc_verr_ok;
            end
            `MISC_SUB_VERW: begin
                o_effect.write_flags = 1'b1;
                o_effect.new_zf      = i_desc_verw_ok;
            end
            `MISC_SUB_LAR: begin
                o_effect.tmp_result  = i_desc_match ? i_desc_lar_result : 32'd0;
                o_effect.write_gpr   = 1'b1;
                o_effect.write_flags = 1'b1;
                o_effect.new_zf      = i_desc_match;
            end
            `MISC_SUB_LSL: begin
                o_effect.tmp_result  = i_desc_match ? i_desc_lsl_result : 32'd0;
                o_effect.write_gpr   = 1'b1;
                o_effect.write_flags = 1'b1;
                o_effect.new_zf      = i_desc_match;
            end
            `MISC_SUB_BOUND: begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                o_effect.mem_write_enable = 1'b0;
            end
            `MISC_SUB_RDTSC: begin
                o_effect.tmp_result    = i_tsc_value[31: 0];
                o_effect.write_gpr     = !i_rdtsc_access_fault;
                o_effect.exc_gp_valid  = i_rdtsc_access_fault;
            end
            `MISC_SUB_RDMSR: begin
                o_effect.tmp_result    = i_msr_eax;
                o_effect.write_gpr     = !i_msr_access_fault;
                o_effect.exc_gp_valid  = i_msr_access_fault;
            end
            `MISC_SUB_WRMSR: begin
                o_effect.exc_gp_valid = i_msr_access_fault;
            end
            `MISC_SUB_RDPMC: begin
                o_effect.tmp_result   = i_pmc_data[31: 0];
                o_effect.write_gpr    = !i_rdpmc_access_fault;
                o_effect.exc_gp_valid = i_rdpmc_access_fault;
            end
            `MISC_SUB_SLDT: begin
                o_effect.tmp_result = {16'h0, i_ldt_selector_r};
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_STR: begin
                o_effect.tmp_result = {16'h0, i_tr_selector_r};
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_MOV_DR: begin
                o_effect.dr_we    = 1'b1;
                o_effect.dr_widx  = i_dest_reg;
                o_effect.dr_wdata = i_src2_data;
            end
            `MISC_SUB_MOV_FROM_DR: begin
                o_effect.tmp_result = i_dr_read_data;
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_MOV_TR: begin
                o_effect.testreg_we    = 1'b1;
                o_effect.testreg_widx  = i_dest_reg;
                o_effect.testreg_wdata = i_src2_data;
            end
            `MISC_SUB_MOV_FROM_TR: begin
                o_effect.tmp_result = i_testreg_read_data;
                o_effect.write_gpr  = 1'b1;
            end
            `MISC_SUB_SYSENTER: begin
                if (i_fast_seg_allowed) begin
                    o_effect.tmp_result  = i_msr_sysenter_esp;
                    o_effect.write_gpr   = 1'b1;
                    o_effect.write_ip    = 1'b1;
                    o_effect.ip_data     = i_msr_sysenter_eip;
                    o_effect.write_flags = 1'b1;
                end else begin
                    o_effect.exc_gp_valid = 1'b1;
                    o_effect.write_gpr    = 1'b0;
                    o_effect.write_ip     = 1'b0;
                end
            end
            `MISC_SUB_SYSEXIT: begin
                if (i_fast_seg_allowed) begin
                    o_effect.tmp_result = i_src2_data;
                    o_effect.write_gpr  = 1'b1;
                    o_effect.write_ip   = 1'b1;
                    o_effect.ip_data    = i_src1_data;
                end else begin
                    o_effect.exc_gp_valid = 1'b1;
                    o_effect.write_gpr    = 1'b0;
                    o_effect.write_ip     = 1'b0;
                end
            end
            `MISC_SUB_FXSAVE, `MISC_SUB_FXRSTOR: begin
                if (i_agu_addr[3: 0] != 4'd0) begin
                    o_effect.exc_gp_valid = 1'b1;
                end else begin
                    o_effect.mem_address      = i_agu_addr;
                    o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
                    o_effect.mem_write_enable = !i_fx_restore;
                    o_effect.mem_write_data   = i_fx_save_word;
                end
            end
            `MISC_SUB_UD: begin
                o_effect.exc_ud_valid = 1'b1;
            end
            default: ;
        endcase
    end

endmodule
`endif
