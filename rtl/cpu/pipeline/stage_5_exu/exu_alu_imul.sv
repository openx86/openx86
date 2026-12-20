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
//  File        : exu_alu_imul.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : IMUL execution unit - signed multiplication
//                Result in EDX:EAX, CF/OF set if sign extension needed
// ----------------------------------------------------------------------------
//  Module Overview:
//  IMUL execution unit performing signed multiplication in one-operand and
//  multi-operand forms.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_imul (
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic         i_has_imm,
    input  logic [ 1: 0] i_mem_size,
    output exu_result_t   o_result,
    output logic [31: 0] o_result_high
);

    logic [31: 0]        right_data;
    logic signed [31: 0] left_operand;
    logic signed [31: 0] right_operand;
    logic signed [63: 0] product;
    logic               overflow;

    assign right_data = i_has_imm ? i_immediate : i_src2_data;
    assign left_operand = (i_mem_size == 2'b00) ? $signed({{24{i_src1_data[ 7]}}, i_src1_data[ 7: 0]}) :
                          (i_mem_size == 2'b01) ? $signed({{16{i_src1_data[15]}}, i_src1_data[15: 0]}) :
                                                  $signed(i_src1_data);
    assign right_operand = (i_mem_size == 2'b00) ? $signed({{24{right_data[ 7]}}, right_data[ 7: 0]}) :
                           (i_mem_size == 2'b01) ? $signed({{16{right_data[15]}}, right_data[15: 0]}) :
                                                   $signed(right_data);
    assign product       = left_operand * right_operand;
    assign overflow      = (i_mem_size == 2'b00) ? (product[63: 8]  != {56{product[ 7]}}) :
                           (i_mem_size == 2'b01) ? (product[63: 16] != {48{product[15]}}) :
                                                   (product[63: 32] != {32{product[31]}});
    assign o_result      = '{result: product[31: 0], cf: overflow, of: overflow, default: '0};
    assign o_result_high = (i_mem_size == 2'b01) ? {16'd0, product[31: 16]} : product[63: 32];

endmodule
