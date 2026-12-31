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
//  File       : v86_sensitive_check_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: v86_sensitive_check IOPL/#GP smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  v86_sensitive_check IOPL/#GP smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify IOPL checking of sensitive instructions in v86 mode
//    - Verify general-protection fault (#GP) on violations
//  Test Flow:
//    1. Set v86/IOPL conditions and execute sensitive instructions
//    2. Observe #GP and related flags
//    3. Compare against expected results
//  Key Checkpoints:
//    - Legal accesses produce no #GP
//    - Violations correctly trigger #GP
// ============================================================================

`timescale 1ns/1ns

module v86_sensitive_check_tb;

    logic        vm;
    logic [ 1: 0] iopl;
    logic        op_cli;
    logic        op_sti;
    logic        op_pushf;
    logic        op_popf;
    logic        op_int;
    logic        op_iret;
    logic        op_in;
    logic        op_out;
    logic        trap_gp;
    int          pass_count;

    v86_sensitive_check dut (
        .i_vm       (vm),
        .i_iopl     (iopl),
        .i_op_cli   (op_cli),
        .i_op_sti   (op_sti),
        .i_op_pushf (op_pushf),
        .i_op_popf  (op_popf),
        .i_op_int   (op_int),
        .i_op_iret  (op_iret),
        .i_op_in    (op_in),
        .i_op_out   (op_out),
        .o_trap_gp  (trap_gp)
    );

    // Verify v86-mode #GP traps for CLI/STI/IN/OUT under the programmed IOPL.
    // Verification objectives:
    //   - Verify IOPL checking of sensitive instructions in v86 mode
    //   - Verify general-protection fault (#GP) on violations
    // Key checkpoints:
    //   - Legal accesses produce no #GP
    //   - Violations correctly trigger #GP
    // Test sequence:
    //   - Drive iopl from 2'd0.
    //   - Drive the stimulus/control signals op_cli, op_sti, op_pushf, op_popf, op_int, op_iret, op_in, op_out to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    //   - Evaluate ~trap_gp and drive the corresponding conditional behavior.
    //   - Drive iopl from 2'd2.
    //   - Evaluate trap_gp and drive the corresponding conditional behavior.
    //   - Drive iopl from 2'd3.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL v86_sensitive_check).
    initial begin
        pass_count = 0;
        vm         = 1'b0; iopl = 2'd0;
        op_cli     = 1'b0; op_sti = 1'b0; op_pushf = 1'b0; op_popf = 1'b0;
        op_int     = 1'b0; op_iret = 1'b0; op_in = 1'b0; op_out = 1'b0;
        #1;
        if (~trap_gp) pass_count++;

        vm = 1'b1; iopl = 2'd2; op_cli = 1'b1;
        #1;
        if (trap_gp) pass_count++;

        iopl = 2'd3;
        #1;
        if (~trap_gp) pass_count++;

        op_cli = 1'b0; op_in = 1'b1; iopl = 2'd0;
        #1;
        if (trap_gp) pass_count++;

        if (pass_count == 4)
            $display("PASS v86_sensitive_check");
        else
            $fatal(1, "FAIL v86_sensitive_check");
        $finish;
    end

endmodule
