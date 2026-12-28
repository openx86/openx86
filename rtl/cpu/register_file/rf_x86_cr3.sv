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
//  File   : rf_x86_cr3.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Control register CR3 storage exposing the page-directory base address.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data and o_page_directory_base.
//
//  Continuous assignments include o_data = register_data;
//  o_page_directory_base = register_data[31: 12].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_cr3 (
    input  logic         i_write_enable,
    input  logic [31: 0] i_write_data,
    output logic [31: 0] o_data,
    output logic [19: 0] o_page_directory_base,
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

assign o_data                = register_data;
assign o_page_directory_base = register_data[31: 12];

endmodule
