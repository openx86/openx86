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
//  File       : exu_alu_imul.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  IMUL execution unit performing signed multiplication in one-operand and
//  multi-operand forms.
// ----------------------------------------------------------------------------
//  Description:
//  Multiplies signed operands after selecting the register or immediate
//  source.
//
//  Byte and word operands are sign extended before multiplication. Overflow
//  checks whether the upper product bits match the sign extension of the
//  selected result width. The carry and overflow fields report that condition.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_imul (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result,
    output logic        [31: 0] o_result_high
);

    logic [31: 0]        right_data;
    logic signed [31: 0] left_operand;
    logic signed [31: 0] right_operand;
    logic signed [63: 0] product;
    logic               overflow;

    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic         mem_size_is_dword;
    assign mem_size_is_byte  = (i_mem_size == 2'b00);
    assign mem_size_is_word  = (i_mem_size == 2'b01);
    assign mem_size_is_dword = (i_mem_size == 2'b10);

    assign right_data = exu_select_src2(i_has_imm, i_immediate, i_src2_data);
    assign left_operand = (mem_size_is_byte) ? $signed({{24{i_src1_data[ 7]}}, i_src1_data[ 7: 0]}) :
                          (mem_size_is_word) ? $signed({{16{i_src1_data[15]}}, i_src1_data[15: 0]}) :
                                                  $signed(i_src1_data);
    assign right_operand = (mem_size_is_byte) ? $signed({{24{right_data[ 7]}}, right_data[ 7: 0]}) :
                           (mem_size_is_word) ? $signed({{16{right_data[15]}}, right_data[15: 0]}) :
                                                   $signed(right_data);
    assign product       = left_operand * right_operand;
    assign overflow      = (mem_size_is_byte) ? (product[63: 8]  != {56{product[ 7]}}) :
                           (mem_size_is_word) ? (product[63: 16] != {48{product[15]}}) :
                                                   (product[63: 32] != {32{product[31]}});
    assign o_result      = '{result: product[31: 0], cf: overflow, of: overflow, default: '0};
    assign o_result_high = (mem_size_is_word) ? {16'd0, product[31: 16]} : product[63: 32];

endmodule
