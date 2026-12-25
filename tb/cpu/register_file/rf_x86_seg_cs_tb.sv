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
//  File        : rf_x86_seg_cs_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify rf_x86_seg_cs reset, write enable, and register views.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking unit testbench for rf_x86_seg_cs (segment register slice)
//  that verifies reset defaults, per-bit write-enable gating and register
//  read views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_seg_cs_tb;
    localparam int LP_WIDTH = 80;
    localparam logic [LP_WIDTH-1: 0] LP_RESET = 80'hf000_0000_ffff_0000_9b0f;
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic [15: 0] selector;
    logic [63: 0] descriptor;
    assign read_data = {selector, descriptor};

    rf_x86_seg_cs dut (
        .i_write_enable     (write_enable),
        .i_write_selector   (write_data[79: 64]),
        .i_write_descriptor (write_data[63: 0]),
        .o_selector         (selector),
        .o_descriptor       (descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if ({selector, descriptor} !== expected) $fatal(1, "FAIL %m segment views");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/register_file/rf_register_checks.svh"
endmodule
