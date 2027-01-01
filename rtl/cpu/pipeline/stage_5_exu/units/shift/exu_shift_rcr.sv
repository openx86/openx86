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
//  File       : exu_shift_rcr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  RCR execution unit performing rotate-right-through-carry with width-correct
//  masking and flag updates.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_has_imm, i_cf and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result = rotate_through_carry(i_src1_data,
//  rotate_count, i_mem_size, i_cf, 1'b1); masked_count =
//  exu_select_count(i_has_imm, i_immediate, i_src2_data); rotate_count =
//  carry_rotate_count(masked_count, i_mem_size).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift_rcr (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    input  logic                i_cf, // Carry flag
    input  logic        [1: 0]  i_mem_size, // Memory size
    output exu_result_t         o_result // Computed result
);

    logic [ 4: 0] masked_count;
    logic [ 4: 0] rotate_count;

    assign masked_count = exu_select_count(i_has_imm, i_immediate, i_src2_data);
    assign rotate_count = carry_rotate_count(masked_count, i_mem_size);
    assign o_result     = rotate_through_carry(i_src1_data, rotate_count, i_mem_size, i_cf, 1'b1);

endmodule
