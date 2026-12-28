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
//  File   : exu_rdtsc.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Time-stamp counter and RDTSC helper. Maintains a free-running 64-bit cycle
//  counter (incrementing while enabled) and exposes its low/high halves as
//  EAX/EDX values for RDTSC retirement.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_enable, i_write and i_write_data.
//
//  The output interface includes o_tsc.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates tsc_r.
//
//  Continuous assignments include o_tsc = tsc_r.
//
//  Clocked updates include tsc_r <= i_write_data; tsc_r <= tsc_r + 64'd1.
// ============================================================================

module exu_rdtsc (
    input  logic         i_enable,
    input  logic         i_write,
    input  logic [63: 0] i_write_data,
    output logic [63: 0] o_tsc,
    input  logic         clk,
    input  logic         rst_n
);

    logic [63: 0] tsc_r;

    always_ff @(posedge clk or negedge rst_n) begin : ff_tsc
        if (~rst_n) begin
            tsc_r <= 64'd0;
        end else if (i_write) begin
            tsc_r <= i_write_data;
        end else if (i_enable) begin
            tsc_r <= tsc_r + 64'd1;
        end
    end

    assign o_tsc = tsc_r;

endmodule
