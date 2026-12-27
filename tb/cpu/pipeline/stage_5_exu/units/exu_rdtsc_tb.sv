// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_rdtsc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_rdtsc test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module exu_rdtsc_tb;
    logic i_enable;
    logic i_write;
    logic [63: 0] i_write_data;
    logic [63: 0] o_tsc;
    logic clk;
    logic rst_n;

    exu_rdtsc u_dut (
        .i_enable     (i_enable),
        .i_write      (i_write),
        .i_write_data (i_write_data),
        .o_tsc        (o_tsc),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    task automatic tick_clock;
        #1;
        clk = 1'b1;
        #1;
        clk = 1'b0;
        #1;
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        i_enable = 1'b0;
        i_write = 1'b0;
        i_write_data = 64'd0;
        tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Reset mismatch");
        rst_n = 1'b1;
        i_enable = 1'b1;
        repeat (3) tick_clock();
        if (o_tsc !== 64'd3) $fatal(1, "Count mismatch");
        i_write = 1'b1;
        i_write_data = 64'hffff_ffff_ffff_fffe;
        tick_clock();
        if (o_tsc !== i_write_data) $fatal(1, "Write mismatch");
        i_write = 1'b0;
        repeat (2) tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Wrap mismatch");
        i_enable = 1'b0;
        tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Hold mismatch");
        $display("PASS exu_rdtsc_tb");
        $finish;
    end
endmodule
