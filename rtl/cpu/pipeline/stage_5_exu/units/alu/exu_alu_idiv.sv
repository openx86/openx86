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
//  File   : exu_alu_idiv.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  IDIV execution unit performing signed 8/16/32-bit division with quotient
//  and remainder generation.
// ----------------------------------------------------------------------------
//  Description:
//  Divides the signed dividend by the signed divisor.
//
//  The combinational datapath computes quotient and remainder and checks the
//  quotient against the selected result width. The divide error output reports
//  invalid division conditions.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_idiv (
    input  logic        [31: 0] i_src1_data,
    input  logic        [63: 0] i_dividend,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result,
    output logic        [31: 0] o_result_high,
    output logic                o_divide_error
);

    logic signed [64: 0] dividend;
    logic signed [64: 0] divisor;
    logic signed [64: 0] quotient;
    logic signed [64: 0] remainder;
    logic                quotient_fits;
    logic [31: 0]         quotient_result;

    // Functional block: Sign-extend the dividend and divisor to the IDIV working width for the operand size.
    always_comb begin
        unique case (i_mem_size)
            2'b00: begin
                dividend = {{49{i_dividend[15]}}, i_dividend[15: 0]};
                divisor  = {{57{i_src1_data[7]}}, i_src1_data[7: 0]};
            end
            2'b01: begin
                dividend = {{33{i_dividend[31]}}, i_dividend[31: 0]};
                divisor  = {{49{i_src1_data[15]}}, i_src1_data[15: 0]};
            end
            default: begin
                dividend = {i_dividend[63], i_dividend};
                divisor  = {{33{i_src1_data[31]}}, i_src1_data};
            end
        endcase
    end

    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic         mem_size_is_dword;
    assign mem_size_is_byte  = (i_mem_size == 2'b00);
    assign mem_size_is_word  = (i_mem_size == 2'b01);
    assign mem_size_is_dword = (i_mem_size == 2'b10);

    assign quotient        = (divisor != 65'sd0) ? dividend / divisor : 65'sd0;
    assign remainder       = (divisor != 65'sd0) ? dividend % divisor : 65'sd0;
    assign quotient_fits   = (mem_size_is_byte) ? (quotient[64: 8] == {57{quotient[7]}}) :
                             (mem_size_is_word) ? (quotient[64: 16] == {49{quotient[15]}}) :
                                                      (quotient[64: 32] == {33{quotient[31]}});
    assign o_divide_error  = (divisor == 65'sd0) || !quotient_fits;
    assign quotient_result = (mem_size_is_byte) ?
                             {16'h0, remainder[7: 0], quotient[7: 0]} : quotient[31: 0];
    assign o_result        = '{result: quotient_result, default: '0};
    assign o_result_high   = remainder[31: 0];

endmodule
