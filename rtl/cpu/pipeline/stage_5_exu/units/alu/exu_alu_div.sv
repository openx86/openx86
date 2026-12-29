// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : exu_alu_div.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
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
