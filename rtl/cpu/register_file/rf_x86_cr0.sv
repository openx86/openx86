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
//  File        : rf_x86_cr0.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : CR0 control register module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Control register CR0 storage exposing the PE, MP, EM, TS and PG
//  mode-control bits.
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

logic [31: 0] register;

always_ff @(posedge clk or negedge rst_n) begin : ff_register
    if (~rst_n) begin
        register <= 32'b0;
    end else if (i_write_enable) begin
        register <= i_write_data;
    end
end

assign o_data = register;
assign o_PE  = register[0];
assign o_MP  = register[1];
assign o_EM  = register[2];
assign o_TS  = register[3];
assign o_R   = register[4];
assign o_PG  = register[31];

endmodule
