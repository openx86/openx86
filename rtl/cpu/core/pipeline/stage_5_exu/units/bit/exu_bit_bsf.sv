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
//  File       : exu_bit_bsf.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  BSF execution unit scanning for the least-significant set bit and reporting
//  the bit index and zero flag.
// ----------------------------------------------------------------------------
//  Description:
//  The result identifies the least significant set bit of the 32-bit source. A
//  zero source sets ZF; the index must not be treated as an architectural
//  destination value in that case.
//
//  Intel Intrinsics Guide reference: _bit_scan_forward (BSF).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_bit_bsf (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    output exu_result_t         o_result // Computed result
);

    logic [31: 0] operand;
    logic [ 4: 0] bit_index;
    logic [31: 0] result;
    wire logic         operand_is_zero = (operand == 32'd0);

    assign operand         = i_src1_data;
    assign bit_index       = exu_bit_scan_lsb(operand);
    assign result          = {27'd0, bit_index};

    assign o_result.result           = result;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = operand_is_zero;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
