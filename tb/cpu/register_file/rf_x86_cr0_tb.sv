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
//  File        : rf_x86_cr0_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify rf_x86_cr0 reset, write enable, and register views.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking unit testbench for rf_x86_cr0 (control register slice) that
//  verifies reset defaults, per-bit write-enable gating and register read
//  views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_cr0_tb;
    localparam int LP_WIDTH = 32;
    localparam logic [LP_WIDTH-1: 0] LP_RESET = '0;
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic pe, mp, em, ts, r_bit, pg;
    rf_x86_cr0 dut (
        .i_write_enable (write_enable),
        .i_write_data   (write_data),
        .o_data         (read_data),
        .o_PE           (pe),
        .o_MP           (mp),
        .o_EM           (em),
        .o_TS           (ts),
        .o_R            (r_bit),
        .o_PG           (pg),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if ({pg, r_bit, ts, em, mp, pe} !== {expected[31], expected[4: 0]})
            $fatal(1, "FAIL %m CR0 views");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/register_file/rf_register_checks.svh"
endmodule
