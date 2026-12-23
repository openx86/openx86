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
//  File        : chip_82077_fdc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_82077_fdc_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_82077_fdc that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify register read/write behavior and status/command semantics of the 82077 floppy disk controller
//    - Verify ignored FIFO writes and fixed no-drive status values
//  Test Flow:
//    1. Issue read/write transactions to each register via the wr/rd tasks
//    2. Check latch readback, fixed FIFO behavior, address decode, and reset
//    3. Summarize comparisons with check/check_eq and count failures
//  Key Checkpoints:
//    - Register readback values match expectations
//    - Failure count is zero and the test ends with PASS
// ============================================================================

// ============================================================================
// chip_82077_fdc testbench: no-drive stub register semantics (DOR/TAPE latches,
// MSR=0x80, DIR DSKCHG=1, fixed FIFO/Status values, 0x3F6 not part of FDC)
// ============================================================================
`timescale 1ns/1ps
module chip_82077_fdc_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk = 0;
    logic        rst_n;
    logic        valid;
    logic        we;
    logic [15: 0] addr;
    logic [ 7: 0] wdata;
    logic [ 7: 0] rdata;

    logic hit_fdc;
    logic cs_n;
    logic wr_n;
    logic rd_n;

    // 0x3F6 is the IDE device-control register and is not decoded by the FDC
    assign hit_fdc = ((addr >= 16'h03F0) && (addr <= 16'h03F5)) ||
                     (addr == 16'h03F7);
    assign cs_n = !(valid && hit_fdc);
    assign wr_n = !(valid && we && hit_fdc);
    assign rd_n = !(valid && !we && hit_fdc);

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_82077_fdc dut (
        .clk    ( clk ),
        .rst_n  ( rst_n ),
        .i_cs_n ( cs_n ),
        .i_rd_n ( rd_n ),
        .i_wr_n ( wr_n ),
        .i_a    ( addr[2: 0] ),
        .i_d    ( wdata ),
        .o_d    ( rdata )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Toggle the initialized clock every 5 ns so bus tasks and the DUT advance
    // on the same 10 ns clock period throughout the directed test.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Assert a decoded write for one clock interval, then release the bus.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(posedge clk);
        valid = 0;
    endtask

    // Functional block: Drive a single I/O read cycle and capture the returned data byte.
    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 0;
        addr  = a;
        @(posedge clk);
        d     = rdata;
        valid = 0;
    endtask

    // Functional block: Record a pass or fail for a boolean condition with a labeled message.
    task automatic check(input logic cond, input string msg);
        if (!cond) begin
            fail_cnt++;
            $error("FAIL: %s", msg);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // Functional block: Compare an 8-bit observed value against an expectation and report the result.
    task automatic check_eq(input logic [ 7: 0] got, input logic [ 7: 0] exp, input string msg);
        if (got !== exp) begin
            fail_cnt++;
            $error("FAIL: %s got=%h exp=%h", msg, got, exp);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    // Initialize the bus and reset the controller before checking its no-drive
    // register defaults. Exercise writable latches, ignored writes, the IDE
    // address exclusion, and reset restoration; terminate on any failed check.
    initial begin : main_test
        logic [ 7: 0] v;
        rst_n = 0;
        valid = 0;
        we    = 0;
        addr  = 16'h03F0;
        wdata = 8'h00;
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // reset default value
        rd(16'h03F2, v);
        check_eq(v, 8'h00, "reset: DOR = 0x00");
        rd(16'h03F4, v);
        check_eq(v, 8'h80, "reset: MSR = 0x80 (RQM, idle)");
        rd(16'h03F7, v);
        check_eq(v, 8'h80, "reset: DIR DSKCHG=1 (no disk)");
        rd(16'h03F0, v);
        check_eq(v, 8'h00, "reset: Status A = 0x00");
        rd(16'h03F1, v);
        check_eq(v, 8'h00, "reset: Status B = 0x00");
        rd(16'h03F5, v);
        check_eq(v, 8'hFF, "reset: FIFO read = 0xFF");

        // DOR / TAPE latch readback
        wr(16'h03F2, 8'h1C);
        rd(16'h03F2, v);
        check_eq(v, 8'h1C, "DOR write/readback");
        wr(16'h03F3, 8'h55);
        rd(16'h03F3, v);
        check_eq(v, 8'h55, "TAPE write/readback");

        // MSRs are read-only: writes are ignored; FIFO writes are ignored
        wr(16'h03F4, 8'hAA);
        rd(16'h03F4, v);
        check_eq(v, 8'h80, "MSR write ignored");
        wr(16'h03F5, 8'h08);
        rd(16'h03F5, v);
        check_eq(v, 8'hFF, "FIFO write ignored, read 0xFF");

        // CCR (0x3F7 write) is ignored; DIR still reports no disk
        wr(16'h03F7, 8'h00);
        rd(16'h03F7, v);
        check_eq(v, 8'h80, "CCR write ignored, DIR DSKCHG stays 1");

        // 0x3F6 (IDE) is outside FDC decode: no chip select, readback 0xFF
        rd(16'h03F6, v);
        check_eq(v, 8'hFF, "0x3F6 not decoded by FDC");

        // reset DOR back to default
        wr(16'h03F2, 8'hFF);
        rst_n = 0;
        repeat (2) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);
        rd(16'h03F2, v);
        check_eq(v, 8'h00, "reset restores DOR = 0x00");

        if (fail_cnt != 0)
            $fatal(1, "chip_82077_fdc_tb FAIL: %0d checks failed", fail_cnt);
        $display("chip_82077_fdc_tb PASS");
        $finish;
    end

endmodule
