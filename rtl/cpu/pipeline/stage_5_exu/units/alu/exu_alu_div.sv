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
//  File   : exu_alu_div.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  DIV execution unit performing unsigned 8/16/32-bit division with quotient
//  and remainder generation.
// ----------------------------------------------------------------------------
//  Description:
//  Divides the supplied unsigned dividend by the selected divisor.
//
//  The quotient and remainder are computed only for a nonzero divisor. The
//  quotient must fit the selected byte, word or doubleword width. A zero
//  divisor or an oversized quotient asserts o_divide_error. The byte result
//  packs the remainder and quotient into the low 16 bits.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_div (
    input  logic        [31: 0] i_src1_data,
    input  logic        [63: 0] i_dividend,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result,
    output logic        [31: 0] o_result_high,
    output logic                o_divide_error
);

    logic [63: 0] divisor;
    logic [63: 0] quotient;
    logic [63: 0] remainder;
    logic         quotient_fits;
    logic [31: 0] quotient_result;

    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic         mem_size_is_dword;
    assign mem_size_is_byte  = (i_mem_size == 2'b00);
    assign mem_size_is_word  = (i_mem_size == 2'b01);
    assign mem_size_is_dword = (i_mem_size == 2'b10);

    assign divisor         = (mem_size_is_byte) ? {56'h0, i_src1_data[7: 0]} :
                             (mem_size_is_word) ? {48'h0, i_src1_data[15: 0]} :
                                                      {32'h0, i_src1_data};
    assign quotient        = (divisor != 64'd0) ? i_dividend / divisor : 64'd0;
    assign remainder       = (divisor != 64'd0) ? i_dividend % divisor : 64'd0;
    assign quotient_fits   = (mem_size_is_byte) ? (quotient[63: 8] == 56'd0) :
                             (mem_size_is_word) ? (quotient[63: 16] == 48'd0) :
                                                      (quotient[63: 32] == 32'd0);
    assign o_divide_error  = (divisor == 64'd0) || !quotient_fits;
    assign quotient_result = (mem_size_is_byte) ?
                             {16'h0, remainder[7: 0], quotient[7: 0]} : quotient[31: 0];
    assign o_result        = '{result: quotient_result, default: '0};
    assign o_result_high   = remainder[31: 0];

endmodule
