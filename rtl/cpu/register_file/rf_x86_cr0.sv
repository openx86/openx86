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
//  File   : rf_x86_cr0.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Control register CR0 storage exposing the PE, MP, EM, TS and PG
//  mode-control bits.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data, o_PE, o_MP, o_EM, o_TS, o_R and o_PG.
//
//  Continuous assignments include o_data = register_data; o_PE =
//  register_data[0]; o_MP = register_data[1]; o_EM = register_data[2]; o_TS =
//  register_data[3].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_cr0 (
    input  logic         i_write_enable,
    input  logic [31: 0] i_write_data,
    output logic [31: 0] o_data,
    output logic         o_PE,
    output logic         o_MP,
    output logic         o_EM,
    output logic         o_TS,
    output logic         o_R,
    output logic         o_PG,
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

assign o_data = register_data;
assign o_PE   = register_data[0];
assign o_MP   = register_data[1];
assign o_EM   = register_data[2];
assign o_TS   = register_data[3];
assign o_R    = register_data[4];
assign o_PG   = register_data[31];

endmodule
