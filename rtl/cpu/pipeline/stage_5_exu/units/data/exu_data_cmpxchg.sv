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
//  File       : exu_data_cmpxchg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CMPXCHG execution unit comparing the accumulator with the destination and
//  exchanging on equality.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate and
//  i_has_imm.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  compute_cf_sub(dest, accumulator); o_result.pf = compute_pf(diff);
//  o_result.af = 1'b0; o_result.zf = compute_zf(diff).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_cmpxchg (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    output exu_result_t         o_result // Computed result
);

    logic [31: 0] dest;
    logic [31: 0] accumulator;
    logic [31: 0] diff;
    wire logic         equal = (dest == accumulator);
    logic [31: 0] result;

    assign dest = i_src1_data;
    assign accumulator = i_src2_data;
    assign diff = dest - accumulator;
    assign result = equal ? i_src2_data : i_src1_data;

    assign o_result.result           = result;
    assign o_result.cf               = compute_cf_sub(dest, accumulator);
    assign o_result.pf               = compute_pf(diff);
    assign o_result.af               = 1'b0;
    assign o_result.zf               = compute_zf(diff);
    assign o_result.sf               = compute_sf(diff);
    assign o_result.of               = compute_of_sub(dest, accumulator);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
