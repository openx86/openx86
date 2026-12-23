// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : x87_cr0_gate_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87_cr0_gate #NM when EM|TS smoke test
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: x87_cr0_gate #NM when EM|TS smoke test.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify #NM gating of x87 instructions when CR0.EM|TS is set
//    - Verify x87 instructions pass once the gating condition is cleared
//  Test Flow:
//    1. Set CR0 EM/TS bits and apply an x87 access
//    2. Check whether #NM is generated
//    3. Clear the control bits and re-check the datapath
//  Key Checkpoints:
//    - #NM is generated correctly when EM|TS is set
//    - No exception occurs after the control bits are cleared
// ============================================================================

`timescale 1ns/1ns

module x87_cr0_gate_tb;

    logic x87_op;
    logic cr0_em;
    logic cr0_ts;
    logic nm;
    int   pass_count;

    x87_cr0_gate dut (
        .i_x87_op       (x87_op),
        .i_cr0_em       (cr0_em),
        .i_cr0_ts       (cr0_ts),
        .o_nm_exception (nm)
    );

    // Verify the CR0 EM/TS gate raises #NM only for x87 operations when set.
    // Verification objectives:
    //   - Verify #NM gating of x87 instructions when CR0.EM|TS is set
    //   - Verify x87 instructions pass once the gating condition is cleared
    // Key checkpoints:
    //   - #NM is generated correctly when EM|TS is set
    //   - No exception occurs after the control bits are cleared
    // Test sequence:
    //   - Drive the stimulus/control signals pass_count, x87_op, cr0_em, cr0_ts to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    //   - Evaluate ~nm and drive the corresponding conditional behavior.
    //   - Evaluate nm and drive the corresponding conditional behavior.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL x87_cr0_gate).
    initial begin
        pass_count = 0;
        x87_op     = 1'b0; cr0_em = 1'b0; cr0_ts = 1'b0;
        #1; if (~nm) pass_count++;
        x87_op = 1'b1;
        #1; if (~nm) pass_count++;
        cr0_em = 1'b1;
        #1; if (nm) pass_count++;
        cr0_em = 1'b0; cr0_ts = 1'b1;
        #1; if (nm) pass_count++;
        if (pass_count == 4)
            $display("PASS x87_cr0_gate");
        else
            $fatal(1, "FAIL x87_cr0_gate");
        $finish;
    end

endmodule
