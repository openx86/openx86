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
//  File   : rf_x86_gpr_ecx.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register ECX (32-bit ECX with 16-bit CX and 8-bit CH/CL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_ECX, i_write_enable_CX,
//  i_write_enable_CL, i_write_enable_CH, i_write_data_ECX, i_write_data_CX,
//  i_write_data_CL, among others.
//
//  The output interface includes o_ECX, o_CX, o_CH and o_CL.
//
//  Continuous assignments include o_ECX = register_data; o_CX =
//  register_data[15: 0]; o_CH = register_data[15: 8]; o_CL = register_data[ 7:
//  0]; write_enable = i_write_enable_ECX | i_write_enable_CX |
//  i_write_enable_CL | i_write_enable_CH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_ecx (
    // Write ports
    input  logic         i_write_enable_ECX,
    input  logic         i_write_enable_CX,
    input  logic         i_write_enable_CL,
    input  logic         i_write_enable_CH,
    input  logic [31: 0] i_write_data_ECX,
    input  logic [15: 0] i_write_data_CX,
    input  logic [7: 0]  i_write_data_CL,
    input  logic [7: 0]  i_write_data_CH,
    // Read ports (natural widths)
    output logic [31: 0] o_ECX,
    output logic [15: 0] o_CX,
    output logic [7: 0]  o_CH,
    output logic [7: 0]  o_CL,
    input  logic         clk,
    input  logic         rst_n
);

logic [31: 0] register_data;
logic [31: 0] write_data;
logic         write_enable;

register #(
    .P_WIDTH       (32),
    .P_RESET_VALUE (32'h0)
) u_register (
    .i_write_enable (write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_enable = i_write_enable_ECX | i_write_enable_CX | i_write_enable_CL | i_write_enable_CH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_ECX) begin
        write_data = i_write_data_ECX;
    end else if (i_write_enable_CX) begin
        write_data[15: 0] = i_write_data_CX;
    end else if (i_write_enable_CL) begin
        write_data[ 7: 0] = i_write_data_CL;
    end else if (i_write_enable_CH) begin
        write_data[15: 8] = i_write_data_CH;
    end
end

assign o_ECX = register_data;
assign o_CX  = register_data[15: 0];
assign o_CH  = register_data[15: 8];
assign o_CL  = register_data[ 7: 0];

endmodule
