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
//  File   : rf_x86_eflags.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  EFLAGS register exposing arithmetic, control and system flag bits to the
//  pipeline.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_CF, o_PF, o_AF, o_ZF, o_SF, o_TF, o_IF,
//  among others.
//
//  Continuous assignments include o_EFLAGS = register_data[31: 0]; o_FLAGS =
//  register_data[15: 0]; o_CF = register_data[ 0]; o_PF = register_data[ 2];
//  o_AF = register_data[ 4].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_eflags (
    input  logic         i_write_enable,
    input  logic [31: 0] i_write_data,
    output logic         o_CF,
    output logic         o_PF,
    output logic         o_AF,
    output logic         o_ZF,
    output logic         o_SF,
    output logic         o_TF,
    output logic         o_IF,
    output logic         o_DF,
    output logic         o_OF,
    output logic [1: 0]  o_IOPL,
    output logic         o_NT,
    output logic         o_RF,
    output logic         o_VM,
    output logic [31: 0] o_EFLAGS,
    output logic [15: 0] o_FLAGS,
    input  logic         clk,
    input  logic         rst_n
);

logic [31: 0] register_data;

register #(
    .P_WIDTH       (32),
    .P_RESET_VALUE (32'b0)
) u_register (
    .i_write_enable (i_write_enable),
    .i_write_data   (i_write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign o_EFLAGS = register_data[31: 0];
assign o_FLAGS  = register_data[15: 0];
assign o_CF     = register_data[    0];
assign o_PF     = register_data[    2];
assign o_AF     = register_data[    4];
assign o_ZF     = register_data[    6];
assign o_SF     = register_data[    7];
assign o_TF     = register_data[    8];
assign o_IF     = register_data[    9];
assign o_DF     = register_data[   10];
assign o_OF     = register_data[   11];
assign o_IOPL   = register_data[13: 12];
assign o_NT     = register_data[   14];
assign o_RF     = register_data[   16];
assign o_VM     = register_data[   17];

endmodule
