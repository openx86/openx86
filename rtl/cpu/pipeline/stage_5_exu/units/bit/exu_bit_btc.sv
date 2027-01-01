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
//  File       : exu_bit_btc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  BTC execution unit testing a selected bit and complementing it in the
//  destination.
// ----------------------------------------------------------------------------
//  Description:
//  The carry flag receives the selected bit before the operation. The result
//  inverts that bit and preserves the other bits.
//
//  Intel Intrinsics Guide reference: _bittestandcomplement (BTC).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_bit_btc (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    output exu_result_t         o_result // Computed result
);

    logic [ 4: 0] bit_index;

    assign bit_index = exu_select_count(i_has_imm, i_immediate, i_src2_data);

    assign o_result.result           = i_src1_data ^ (32'b1 << bit_index);
    assign o_result.cf               = i_src1_data[bit_index];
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
