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
//  File        : rf_x86_idtr_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify rf_x86_idtr reset, write enable, and register views.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking unit testbench for rf_x86_idtr (architectural state register
//  slice) that verifies reset defaults, per-bit write-enable gating and
//  register read views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_idtr_tb;
    localparam int LP_WIDTH = 48;
    localparam logic [LP_WIDTH-1: 0] LP_RESET = 48'h0000_0000_03ff;
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic [15: 0] limit_view;
    logic [31: 0] base_view;
    assign read_data = {base_view, limit_view};

    rf_x86_idtr dut (
        .idtr_write_enable     (write_enable),
        .idtr_write_data_limit (write_data[15: 0]),
        .idtr_write_data_base  (write_data[47: 16]),
        .idtr_limit            (limit_view),
        .idtr_base             (base_view),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if (read_data !== expected) $fatal(1, "FAIL %m view");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/register_file/rf_register_checks.svh"
endmodule
