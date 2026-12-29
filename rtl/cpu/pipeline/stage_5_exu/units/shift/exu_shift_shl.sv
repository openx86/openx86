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
//  File       : exu_shift_shl.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SHL execution unit performing logical left shift with width-correct masking
//  and flag updates.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_has_imm and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  result_flags_valid ? shifted_out_msb : 1'b0; o_result.pf =
//  result_flags_valid ? compute_pf(result) : 1'b0; o_result.af = 1'b0;
//  o_result.zf = result_flags_valid ? compute_zf(result) : 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift_shl (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [31: 0] shift_operand;
    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic [ 4: 0] shift_count;
    logic [31: 0] result;
    logic [31: 0] shifted_out;
    logic         result_flags_valid;
    logic         shifted_out_msb;
    logic         result_msb;
    logic         operand_msb;

    assign mem_size_is_byte  = (i_mem_size == 2'b00);
    assign mem_size_is_word  = (i_mem_size == 2'b01);
    assign shift_operand       = exu_width_mask(i_src1_data, i_mem_size);
    assign shift_count         = exu_select_count(i_has_imm, i_immediate, i_src2_data);
    assign result              = shift_operand << shift_count;
    assign shifted_out         = shift_operand << (shift_count - 1'b1);
    assign result_flags_valid  = (shift_count != 5'd0);
    assign shifted_out_msb     = mem_size_is_byte ? shifted_out[ 7] :
                                 mem_size_is_word ? shifted_out[15] :
                                                         shifted_out[31];
    assign result_msb          = mem_size_is_byte ? result[ 7] :
                                 mem_size_is_word ? result[15] :
                                                         result[31];
    assign operand_msb         = mem_size_is_byte ? shift_operand[ 7] :
                                 mem_size_is_word ? shift_operand[15] :
                                                         shift_operand[31];

    assign o_result.result           = result;
    assign o_result.cf               = result_flags_valid ? shifted_out_msb : 1'b0;
    assign o_result.pf               = result_flags_valid ? compute_pf(result) : 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = result_flags_valid ? compute_zf(result) : 1'b0;
    assign o_result.sf               = result_flags_valid ? compute_sf(result) : 1'b0;
    assign o_result.of               = (shift_count == 5'd1) ? (result_msb ^ operand_msb) : 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
