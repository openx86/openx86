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
//  File        : pipeline_controller_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed testbench for pipeline_controller stall/flush/halt logic
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for pipeline_controller that verifies stall,
//  flush and halt generation for memory stalls, multi-cycle stalls, branches,
//  exceptions and HLT, reporting PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify generation of stall, flush, and halt by the pipeline controller
//    - Cover memory stalls, multi-cycle stalls, branches, exceptions, and HLT
//  Test Flow:
//    1. Apply input conditions via check_cond
//    2. Check stall/flush/halt outputs item by item
//    3. Summarize failures
//  Key Checkpoints:
//    - Control signals match expectations in every scenario
//    - Failure count is zero and the test ends with PASS
// ============================================================================

`timescale 1ns/1ps

module pipeline_controller_tb;

    logic i_branch_taken;
    logic i_mem_stall;
    logic i_multicycle_stall;
    logic i_exception_valid;
    logic i_hlt;
    logic o_stall_ifu;
    logic o_stall_dec;
    logic o_stall_reg;
    logic o_stall_exu;
    logic o_flush_ifu;
    logic o_flush_dec;
    logic o_flush_reg;
    logic o_flush_exu;
    logic o_halted;
    logic clk;
    logic rst_n;

    pipeline_controller u_dut (
        .i_branch_taken       (i_branch_taken),
        .i_mem_stall          (i_mem_stall),
        .i_multicycle_stall   (i_multicycle_stall),
        .i_exception_valid    (i_exception_valid),
        .i_hlt                (i_hlt),
        .o_stall_ifu          (o_stall_ifu),
        .o_stall_dec          (o_stall_dec),
        .o_stall_reg          (o_stall_reg),
        .o_stall_exu          (o_stall_exu),
        .o_flush_ifu          (o_flush_ifu),
        .o_flush_dec          (o_flush_dec),
        .o_flush_reg          (o_flush_reg),
        .o_flush_exu          (o_flush_exu),
        .o_halted             (o_halted),
        .clk                  (clk),
        .rst_n                (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // Report a labeled failure and stop the simulation when a condition is false.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic check_cond(input logic cond, input string msg);
        if (!cond) begin
            $display("FAIL pipeline_controller_tb: %s", msg);
            $finish(1);
        end
    endtask

    // Exercise stall, flush, halt, and wake behavior of the pipeline controller.
    // Verification objectives:
    //   - Verify generation of stall, flush, and halt by the pipeline controller
    //   - Cover memory stalls, multi-cycle stalls, branches, exceptions, and HLT
    // Key checkpoints:
    //   - Control signals match expectations in every scenario
    //   - Failure count is zero and the test ends with PASS
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_branch_taken, i_mem_stall, i_multicycle_stall, i_exception_valid, i_hlt to their programmed values.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Advance simulation time by 1 1 ns.
    //   - Invoke check_cond to report a labeled failure and stop the simulation when a condition is false.
    //   - Advance to the next rising edge of the clock.
    //   - Emit a diagnostic/progress message (pipeline_controller_tb PASS).
    //   - Terminate the simulation with $finish.
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        i_branch_taken = 1'b0;
        i_mem_stall = 1'b0;
        i_multicycle_stall = 1'b0;
        i_exception_valid = 1'b0;
        i_hlt = 1'b0;

        repeat (2) @(posedge clk);
        #1;
        rst_n = 1'b1;
        #1;

        // Idle: no stalls, no flushes, not halted.
        check_cond(!o_stall_ifu && !o_stall_dec && !o_stall_reg && !o_stall_exu,
                   "unexpected stall in idle");
        check_cond(!o_flush_ifu && !o_flush_dec && !o_flush_reg && !o_flush_exu,
                   "unexpected flush in idle");
        check_cond(!o_halted, "unexpected halted in idle");

        // Memory stall freezes every stage.
        i_mem_stall = 1'b1;
        #1;
        check_cond(o_stall_ifu && o_stall_dec && o_stall_reg && o_stall_exu,
                   "mem stall did not freeze all stages");
        i_mem_stall = 1'b0;
        #1;

        // Multi-cycle stall freezes IFU/DEC/REG but not EXU.
        i_multicycle_stall = 1'b1;
        #1;
        check_cond(o_stall_ifu && o_stall_dec && o_stall_reg && !o_stall_exu,
                   "multicycle stall mask incorrect");
        i_multicycle_stall = 1'b0;
        #1;

        // Branch flush clears IFU/DEC/REG but not EXU.
        i_branch_taken = 1'b1;
        #1;
        check_cond(o_flush_ifu && o_flush_dec && o_flush_reg && !o_flush_exu,
                   "branch flush mask incorrect");
        i_branch_taken = 1'b0;
        #1;

        // Exception flush clears all stages including EXU.
        i_exception_valid = 1'b1;
        #1;
        check_cond(o_flush_ifu && o_flush_dec && o_flush_reg && o_flush_exu,
                   "exception flush mask incorrect");
        i_exception_valid = 1'b0;
        #1;

        // HLT sets halted after the clock edge and stalls IFU/DEC.
        @(negedge clk);
        i_hlt = 1'b1;
        @(posedge clk);
        #1;
        check_cond(o_halted, "hlt did not set halted");
        check_cond(o_stall_ifu && o_stall_dec && !o_stall_reg && !o_stall_exu,
                   "halt stall mask incorrect");
        i_hlt = 1'b0;

        // Exception clears the halted state.
        @(negedge clk);
        i_exception_valid = 1'b1;
        @(posedge clk);
        #1;
        check_cond(!o_halted, "exception did not clear halted");
        check_cond(!o_stall_ifu && !o_stall_dec, "stall persisted after exception");
        i_exception_valid = 1'b0;
        #1;
        check_cond(!o_halted, "halted reasserted unexpectedly");

        $display("pipeline_controller_tb PASS");
        $finish;
    end

endmodule
