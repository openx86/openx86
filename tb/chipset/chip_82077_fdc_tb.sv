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
// ============================================================================

// ============================================================================
// chip_82077_fdc testbench：无驱动器 stub 寄存器语义（DOR/TAPE 锁存，
// MSR=0x80、DIR DSKCHG=1、FIFO/Status 固定值、0x3F6 不属于 FDC）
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

    // 0x3F6 为 IDE 设备控制寄存器，不归 FDC 译码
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
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(posedge clk);
        valid = 0;
    endtask

    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 0;
        addr  = a;
        @(posedge clk);
        d     = rdata;
        valid = 0;
    endtask

    task automatic check(input logic cond, input string msg);
        if (!cond) begin
            fail_cnt++;
            $error("FAIL: %s", msg);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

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

        // 复位默认值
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

        // DOR / TAPE 锁存回读
        wr(16'h03F2, 8'h1C);
        rd(16'h03F2, v);
        check_eq(v, 8'h1C, "DOR write/readback");
        wr(16'h03F3, 8'h55);
        rd(16'h03F3, v);
        check_eq(v, 8'h55, "TAPE write/readback");

        // MSR 只读：写入忽略；FIFO 写入忽略
        wr(16'h03F4, 8'hAA);
        rd(16'h03F4, v);
        check_eq(v, 8'h80, "MSR write ignored");
        wr(16'h03F5, 8'h08);
        rd(16'h03F5, v);
        check_eq(v, 8'hFF, "FIFO write ignored, read 0xFF");

        // CCR（0x3F7 写）忽略，DIR 仍报无盘
        wr(16'h03F7, 8'h00);
        rd(16'h03F7, v);
        check_eq(v, 8'h80, "CCR write ignored, DIR DSKCHG stays 1");

        // 0x3F6（IDE）不在 FDC 译码内：无片选，读回 0xFF
        rd(16'h03F6, v);
        check_eq(v, 8'hFF, "0x3F6 not decoded by FDC");

        // 复位 DOR 回到默认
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
