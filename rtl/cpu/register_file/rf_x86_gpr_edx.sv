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
//  File   : rf_x86_gpr_edx.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EDX (32-bit EDX with 16-bit DX and 8-bit DH/DL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EDX, i_write_enable_DX,
//  i_write_enable_DL, i_write_enable_DH, i_write_data_EDX, i_write_data_DX,
//  i_write_data_DL, among others.
//
//  The output interface includes o_EDX, o_DX, o_DH and o_DL.
//
//  Continuous assignments include o_EDX = register_data; o_DX =
//  register_data[15: 0]; o_DH = register_data[15: 8]; o_DL = register_data[ 7:
//  0]; write_enable = i_write_enable_EDX | i_write_enable_DX |
//  i_write_enable_DL | i_write_enable_DH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_edx (
    // Write ports
    input  logic         i_write_enable_EDX,
    input  logic         i_write_enable_DX,
    input  logic         i_write_enable_DL,
    input  logic         i_write_enable_DH,
    input  logic [31: 0] i_write_data_EDX,
    input  logic [15: 0] i_write_data_DX,
    input  logic [7: 0]  i_write_data_DL,
    input  logic [7: 0]  i_write_data_DH,
    // Read ports (natural widths)
    output logic [31: 0] o_EDX,
    output logic [15: 0] o_DX,
    output logic [7: 0]  o_DH,
    output logic [7: 0]  o_DL,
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

assign write_enable = i_write_enable_EDX | i_write_enable_DX | i_write_enable_DL | i_write_enable_DH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EDX) begin
        write_data = i_write_data_EDX;
    end else if (i_write_enable_DX) begin
        write_data[15: 0] = i_write_data_DX;
    end else if (i_write_enable_DL) begin
        write_data[ 7: 0] = i_write_data_DL;
    end else if (i_write_enable_DH) begin
        write_data[15: 8] = i_write_data_DH;
    end
end

assign o_EDX = register_data;
assign o_DX  = register_data[15: 0];
assign o_DH  = register_data[15: 8];
assign o_DL  = register_data[ 7: 0];

endmodule
