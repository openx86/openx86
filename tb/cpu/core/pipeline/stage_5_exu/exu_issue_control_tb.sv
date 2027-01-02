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
//  File       : exu_issue_control_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify exu_issue_control behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify exu_issue_control behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module exu_issue_control_tb;

    logic                               i_fpu_exception_r;
    logic        [31: 0]                i_cr0_data;
    logic        [15: 0]                i_fpu_fsw;
    logic        [ 1: 0]                i_iopl;
    logic                               i_protected_mode;
    logic        [ 5: 0][63: 0]         i_segment_descriptor;
    logic                               i_vm;
    logic        [15: 0]                i_fpu_fsw_wdata;
    logic                               i_fpu_fsw_we;
    logic                               i_reg_stage_valid;
    micro_op_t                          i_reg_uop;
    logic                               o_issue_valid;
    logic                               o_mmx_nm;
    logic                               o_mmx_ud;
    logic                               o_pipe_hlt;
    logic                               o_reg_uop_is_misc;
    logic                               o_stack_addr_32;
    logic                               o_v86_trap_gp;
    logic                               o_x87_nm;
    logic                               o_x87_pending;
    logic                               clk;
    logic                               rst_n;

    exu_issue_control dut (
        .i_fpu_exception_r    (i_fpu_exception_r),
        .i_cr0_data           (i_cr0_data),
        .i_fpu_fsw            (i_fpu_fsw),
        .i_iopl               (i_iopl),
        .i_protected_mode     (i_protected_mode),
        .i_segment_descriptor (i_segment_descriptor),
        .i_vm                 (i_vm),
        .i_fpu_fsw_wdata      (i_fpu_fsw_wdata),
        .i_fpu_fsw_we         (i_fpu_fsw_we),
        .i_reg_stage_valid    (i_reg_stage_valid),
        .i_reg_uop            (i_reg_uop),
        .o_issue_valid        (o_issue_valid),
        .o_mmx_nm             (o_mmx_nm),
        .o_mmx_ud             (o_mmx_ud),
        .o_pipe_hlt           (o_pipe_hlt),
        .o_reg_uop_is_misc    (o_reg_uop_is_misc),
        .o_stack_addr_32      (o_stack_addr_32),
        .o_v86_trap_gp        (o_v86_trap_gp),
        .o_x87_nm             (o_x87_nm),
        .o_x87_pending        (o_x87_pending),
        .clk                  (clk),
        .rst_n                (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_fpu_exception_r = '0;
        i_cr0_data = '0;
        i_fpu_fsw = '0;
        i_iopl = '0;
        i_protected_mode = '0;
        i_segment_descriptor = '0;
        i_vm = '0;
        i_fpu_fsw_wdata = '0;
        i_fpu_fsw_we = '0;
        i_reg_stage_valid = '0;
        i_reg_uop = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_reg_stage_valid = 1'b1;
        i_reg_uop.uop_opcode = `UOP_MMX;
        i_cr0_data[2] = 1'b1;
        #1;
        if (!o_mmx_ud || o_issue_valid)
            $fatal(1, "FAIL MMX emulation gate");
        i_cr0_data = 32'h8;
        #1;
        if (!o_mmx_nm || o_issue_valid)
            $fatal(1, "FAIL MMX task switched gate");
        i_reg_uop.uop_opcode = `UOP_X87;
        i_reg_uop.uop_eee = `EXE_X87_FWAIT;
        i_cr0_data = 32'h8;
        #1;
        if (o_x87_nm || !o_issue_valid)
            $fatal(1, "FAIL WAIT without MP");
        i_cr0_data = 32'ha;
        #1;
        if (!o_x87_nm || o_issue_valid)
            $fatal(1, "FAIL WAIT with MP");
        i_reg_uop.uop_opcode = `UOP_MISC;
        i_reg_uop.uop_immediate = `MISC_SUB_HLT;
        i_cr0_data = 32'h0;
        #1;
        if (!o_pipe_hlt || !o_issue_valid)
            $fatal(1, "FAIL halt issue");
        $display("PASS exu_issue_control_tb");
        $finish;
    end

endmodule
