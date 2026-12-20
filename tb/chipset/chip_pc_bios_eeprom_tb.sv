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
//  File        : chip_pc_bios_eeprom_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_pc_bios_eeprom_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_pc_bios_eeprom that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ============================================================================

// ============================================================================
// chip_pc_bios_eeprom testbench：系统 BIOS 窗口（E0000–FFFFF，17 位偏移）
// 32 位写读、扩展 ROM 窗口（C0000–DFFFF）别名读、复位期间写被忽略
// ============================================================================
`timescale 1ns/1ps
module chip_pc_bios_eeprom_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk = 0;
    logic        rst_n;
    logic [16: 0] sys_off;
    logic [31: 0] sys_rdata;
    logic        sys_we;
    logic [31: 0] sys_wdata;
    logic [16: 0] ext_off;
    logic [31: 0] ext_rdata;

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_pc_bios_eeprom dut (
        .clk                 (clk),
        .rst_n               (rst_n),
        .i_sys_bios_byte_off (sys_off),
        .o_sys_bios_rdata    (sys_rdata),
        .i_sys_bios_we       (sys_we),
        .i_sys_bios_wdata    (sys_wdata),
        .i_ext_bios_byte_off (ext_off),
        .o_ext_bios_rdata    (ext_rdata)
    );

    // ============================================================
    // clock generation
    // ============================================================
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    task automatic wr_sys(input logic [16: 0] off, input logic [31: 0] d);
        // 激励在 negedge 驱动、negedge 撤销，避免与 DUT 采样沿竞争
        @(negedge clk);
        sys_off   = off;
        sys_wdata = d;
        sys_we    = 1;
        @(posedge clk);
        @(negedge clk);
        sys_we     = 0;
    endtask

    task automatic check(input logic cond, input string msg);
        if (!cond) begin
            fail_cnt++;
            $error("FAIL: %s", msg);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    task automatic check_eq(input logic [31: 0] got, input logic [31: 0] exp, input string msg);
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
        rst_n     = 0;
        sys_off   = 17'h00000;
        sys_wdata = 32'h0;
        sys_we    = 0;
        ext_off   = 17'h00000;
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // 复位向量区写读（SeaBIOS 影子写路径）
        wr_sys(17'h1FFF0, 32'h12AB_CD34);
        sys_off = 17'h1FFF0;
        @(negedge clk);
        check_eq(sys_rdata, 32'h12AB_CD34, "sys window write/readback at 0x1FFF0");

        // 扩展 ROM 窗口别名读同一映像（低 17 位偏移）
        ext_off = 17'h1FFF0;
        @(negedge clk);
        check_eq(ext_rdata, 32'h12AB_CD34, "ext window aliases same image at 0x1FFF0");

        // 低地址窗口写读
        wr_sys(17'h00010, 32'hAA55_1234);
        sys_off = 17'h00010;
        @(negedge clk);
        check_eq(sys_rdata, 32'hAA55_1234, "sys window write/readback at 0x00010");
        ext_off = 17'h00010;
        @(negedge clk);
        check_eq(ext_rdata, 32'hAA55_1234, "ext window alias at 0x00010");

        // 连续多字写读
        wr_sys(17'h00200, 32'h1122_3344);
        wr_sys(17'h00204, 32'h5566_7788);
        wr_sys(17'h00208, 32'h99AA_BBCC);
        sys_off = 17'h00200;
        @(negedge clk);
        check_eq(sys_rdata, 32'h1122_3344, "burst word 0 @0x200");
        sys_off = 17'h00204;
        @(negedge clk);
        check_eq(sys_rdata, 32'h5566_7788, "burst word 1 @0x204");
        sys_off = 17'h00208;
        @(negedge clk);
        check_eq(sys_rdata, 32'h99AA_BBCC, "burst word 2 @0x208");

        // Reset discards the shadow and exposes the original ROM bytes.
        {dut.mem[17'h00033], dut.mem[17'h00032],
         dut.mem[17'h00031], dut.mem[17'h00030]} = 32'h4433_2211;
        wr_sys(17'h00030, 32'h1111_1111);
        rst_n = 0;
        wr_sys(17'h00030, 32'h2222_2222);
        rst_n = 1;
        repeat (2) @(posedge clk);
        sys_off = 17'h00030;
        @(negedge clk);
        check_eq(sys_rdata, 32'h4433_2211, "reset restores ROM and ignores writes");

        if (fail_cnt != 0)
            $fatal(1, "chip_pc_bios_eeprom_tb FAIL: %0d checks failed", fail_cnt);
        $display("chip_pc_bios_eeprom_tb PASS");
        $finish;
    end

endmodule
