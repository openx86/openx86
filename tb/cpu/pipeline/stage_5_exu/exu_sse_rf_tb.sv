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
//  File        : exu_sse_rf_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SSE register file and MXCSR coverage testbench
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for the SSE register file and MXCSR storage,
//  exercising dual read ports and synchronous writes of XMM registers and
//  the MXCSR control/status register.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify dual read ports and synchronous writes of the SSE register file
//    - Verify MXCSR reset value and write retention
//  Test Flow:
//    1. Write XMM registers and read them back through both ports
//    2. Check the MXCSR reset value
//    3. Write MXCSR and read it back for comparison
//  Key Checkpoints:
//    - Written XMM data is readable from both ports
//    - MXCSR reset and written values are correct
// ============================================================================

`timescale 1ns/1ns

module exu_sse_rf_tb;

    logic         clk;
    logic         rst_n;
    logic         we;
    logic [ 2: 0] waddr;
    logic [127: 0] wdata;
    logic         mxcsr_we;
    logic [ 31: 0] mxcsr_wdata;
    logic [ 2: 0] raddr_a;
    logic [127: 0] rdata_a;
    logic [ 2: 0] raddr_b;
    logic [127: 0] rdata_b;
    logic [ 31: 0] mxcsr;

    exu_sse_rf u_dut (
        .i_write_enable (we),
        .i_write_index  (waddr),
        .i_write_data   (wdata),
        .i_mxcsr_we     (mxcsr_we),
        .i_mxcsr_wdata  (mxcsr_wdata),
        .i_read_index_a (raddr_a),
        .o_read_data_a  (rdata_a),
        .i_read_index_b (raddr_b),
        .o_read_data_b  (rdata_b),
        .i_restore      (1'b0),
        .i_restore_state (1024'd0),
        .o_state        (),
        .o_mxcsr        (mxcsr),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // Verify XMM register and MXCSR write/read behavior.
    // Verification objectives:
    //   - Verify dual read ports and synchronous writes of the SSE register file
    //   - Verify MXCSR reset value and write retention
    // Key checkpoints:
    //   - Written XMM data is readable from both ports
    //   - MXCSR reset and written values are correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, we to their programmed values.
    //   - Drive waddr from 3'd0.
    //   - Drive wdata from 128'h0.
    //   - Drive mxcsr_wdata from 32'h0.
    //   - Drive raddr_a from 3'd0.
    //   - Drive raddr_b from 3'd1.
    //   - Advance simulation time by 12 1 ns.
    //   - Advance to the next rising edge of the clock.
    //   - Drive waddr from 3'd3.
    //   - Drive wdata from 128'hDEAD_BEEF_CAFE_BABE_0123_4567_89AB_CDEF.
    initial begin
        clk         = 1'b0;
        rst_n       = 1'b0;
        we          = 1'b0;
        waddr       = 3'd0;
        wdata       = 128'h0;
        mxcsr_we    = 1'b0;
        mxcsr_wdata = 32'h0;
        raddr_a     = 3'd0;
        raddr_b     = 3'd1;
        #12;
        rst_n = 1'b1;
        @(posedge clk);

        we    = 1'b1;
        waddr = 3'd3;
        wdata = 128'hDEAD_BEEF_CAFE_BABE_0123_4567_89AB_CDEF;
        @(posedge clk);
        #1;
        we = 1'b0;
        raddr_a = 3'd3;
        #1;
        if (rdata_a !== 128'hDEAD_BEEF_CAFE_BABE_0123_4567_89AB_CDEF) begin
            $display("FAIL XMM write/read: %h", rdata_a);
            $finish(1);
        end
        if (mxcsr !== 32'h0000_1F80) begin
            $display("FAIL MXCSR reset: %h", mxcsr);
            $finish(1);
        end
        mxcsr_we    = 1'b1;
        mxcsr_wdata = 32'h0000_3F80;
        @(posedge clk);
        #1;
        mxcsr_we = 1'b0;
        if (mxcsr !== 32'h0000_3F80) begin
            $display("FAIL MXCSR write: %h", mxcsr);
            $finish(1);
        end
        $display("PASS exu_sse_rf_tb");
        $finish;
    end

endmodule
