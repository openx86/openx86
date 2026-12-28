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
//  File   : register.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Parameterized synchronous register with write enable and asynchronous
//  active-low reset to a configurable reset value.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates register_data.
//
//  Continuous assignments include o_data = register_data.
//
//  Clocked updates include register_data <= P_RESET_VALUE; register_data <=
//  i_write_data.
// ============================================================================

module register #(
    parameter int                    P_WIDTH       = 32,  // Storage width in bits
    parameter logic [P_WIDTH - 1: 0] P_RESET_VALUE = '0   // Reset value loaded on ~rst_n
) (
    // =========================
    // storage interface
    // =========================
    input  logic                     i_write_enable,
    input  logic [P_WIDTH - 1: 0]    i_write_data,
    output logic [P_WIDTH - 1: 0]    o_data,

    // =========================
    // clock and reset
    // =========================
    input  logic                     clk,
    input  logic                     rst_n
);

    logic [P_WIDTH - 1: 0] register_data;

    // 异步低有效复位加载架构默认复位值；写使能有效时在时钟上升沿锁存写数据
    always_ff @(posedge clk or negedge rst_n) begin : ff_register
        if (~rst_n) begin
            register_data <= P_RESET_VALUE;
        end else if (i_write_enable) begin
            register_data <= i_write_data;
        end
    end

    assign o_data = register_data;

endmodule
