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
//  File        : rf_x87_fpu_fcw_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify rf_x87_fpu_fcw reset, write enable, and register views.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking unit testbench for rf_x87_fpu_fcw (x87 FPU register slice)
//  that verifies reset defaults, per-bit write-enable gating and register
//  read views.
// ============================================================================
`timescale 1ns/1ns

module rf_x87_fpu_fcw_tb;
    localparam int LP_WIDTH = 16;
    localparam logic [LP_WIDTH-1: 0] LP_RESET = 16'h037f;
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;

    rf_x87_fpu_fcw dut (
        .i_write_enable (write_enable),
        .i_write_data   (write_data),
        .o_data         (read_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if (read_data !== expected) $fatal(1, "FAIL %m view");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/register_file/rf_register_checks.svh"
endmodule
