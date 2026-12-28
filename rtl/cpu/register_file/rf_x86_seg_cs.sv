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
//  File   : rf_x86_seg_cs.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CS segment register storing the selector and cached code-segment
//  descriptor.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable, i_write_selector and
//  i_write_descriptor.
//
//  The output interface includes o_selector and o_descriptor.
//
//  Continuous assignments include o_selector = register_data[79: 64];
//  o_descriptor = register_data[63: 0]; write_data = {i_write_selector,
//  i_write_descriptor}.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_seg_cs (
    input  logic         i_write_enable,
    input  logic [15: 0] i_write_selector,
    input  logic [63: 0] i_write_descriptor,
    output logic [15: 0] o_selector,
    output logic [63: 0] o_descriptor,
    input  logic         clk,
    input  logic         rst_n
);

// PC 兼容复位: CS=F000 配合 EIP=FFF0 指向 FFFF0; 隐藏描述符缓存对应实模式代码段
logic [79: 0] register_data;
logic [79: 0] write_data;

register #(
    .P_WIDTH       (80),
    .P_RESET_VALUE (80'hF000_0000_FFFF_0000_9B0F)
) u_register (
    .i_write_enable (i_write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_data   = {i_write_selector, i_write_descriptor};
assign o_selector   = register_data[79: 64];
assign o_descriptor = register_data[63: 0];

endmodule
