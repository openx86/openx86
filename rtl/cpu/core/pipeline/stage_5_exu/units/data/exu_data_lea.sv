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
//  File       : exu_data_lea.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  LEA execution unit computing the effective address of a memory operand
//  without accessing memory.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_displacement,
//  i_agu_base, i_agu_index and i_sib_scale.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = effective_addr;
//  o_result.cf = 1'b0; o_result.pf = 1'b0; o_result.af = 1'b0; o_result.zf =
//  1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_lea (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_displacement, // Displacement
    input  logic                i_agu_base, // Address generation unit base
    input  logic                i_agu_index, // Address generation unit index
    input  logic        [1: 0]  i_sib_scale, // Sib scale
    output exu_result_t         o_result // Computed result
);

    wire logic [31: 0] index_term = i_agu_index ? (i_src2_data << i_sib_scale) : 32'h0;

    wire logic [31: 0] effective_addr = (i_agu_base ? i_src1_data : 32'h0) +
                            index_term + i_displacement;

    assign o_result.result           = effective_addr;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
