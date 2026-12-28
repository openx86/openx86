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
//  File   : rf_x86_gpr_eax.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EAX (32-bit EAX with 16-bit AX and 8-bit AH/AL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EAX, i_write_enable_AX,
//  i_write_enable_AL, i_write_enable_AH, i_write_data_EAX, i_write_data_AX,
//  i_write_data_AL, among others.
//
//  The output interface includes o_EAX, o_AX, o_AH and o_AL.
//
//  Continuous assignments include o_EAX = register_data; o_AX =
//  register_data[15: 0]; o_AH = register_data[15: 8]; o_AL = register_data[ 7:
//  0]; write_enable = i_write_enable_EAX | i_write_enable_AX |
//  i_write_enable_AL | i_write_enable_AH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_eax (
    // Write ports
    input  logic         i_write_enable_EAX,
    input  logic         i_write_enable_AX,
    input  logic         i_write_enable_AL,
    input  logic         i_write_enable_AH,
    input  logic [31: 0] i_write_data_EAX,
    input  logic [15: 0] i_write_data_AX,
    input  logic [7: 0]  i_write_data_AL,
    input  logic [7: 0]  i_write_data_AH,
    // Read ports (natural widths)
    output logic [31: 0] o_EAX,
    output logic [15: 0] o_AX,
    output logic [7: 0]  o_AH,
    output logic [7: 0]  o_AL,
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

assign write_enable = i_write_enable_EAX | i_write_enable_AX | i_write_enable_AL | i_write_enable_AH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EAX) begin
        write_data = i_write_data_EAX;
    end else if (i_write_enable_AX) begin
        write_data[15: 0] = i_write_data_AX;
    end else if (i_write_enable_AL) begin
        write_data[ 7: 0] = i_write_data_AL;
    end else if (i_write_enable_AH) begin
        write_data[15: 8] = i_write_data_AH;
    end
end

assign o_EAX = register_data;
assign o_AX  = register_data[15: 0];
assign o_AH  = register_data[15: 8];
assign o_AL  = register_data[ 7: 0];

endmodule
