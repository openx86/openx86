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
//  File        : rf_x86_gpr_esi_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify rf_x86_gpr_esi reset, write enable, and register views.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking unit testbench for rf_x86_gpr_esi (general-purpose register
//  slice) that verifies reset defaults, per-bit write-enable gating and
//  register read views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_gpr_esi_tb;
    localparam int LP_WIDTH = 32;
    localparam logic [LP_WIDTH-1: 0] LP_RESET = '0;
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic word_enable;
    logic [15: 0] word_data;
    rf_x86_gpr_esi dut (
        .i_write_enable_ESI (write_enable),
        .i_write_data_ESI   (write_data),
        .o_ESI              (read_data),
        .i_write_enable_SI  (word_enable),
        .i_write_data_SI    (word_data),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if (read_data !== expected) $fatal(1, "FAIL %m view");
    endtask

    task automatic test_partial;
        write_data = 32'h1234_5678;
        write_enable = 1'b1;
        tick();
        write_enable = 1'b0;
        word_enable = 1'b1;
        word_data = 16'hfedc;
        tick();
        check_value(32'h1234_fedc);
        word_enable = 1'b0;
    endtask

    `include "tb/cpu/register_file/rf_register_checks.svh"
endmodule
