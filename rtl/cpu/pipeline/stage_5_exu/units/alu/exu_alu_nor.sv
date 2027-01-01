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
//  File       : exu_alu_nor.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational bitwise NOR execution unit. Computes the one's-complement OR
//  of the selected source operands and produces the architected status flags
//  (CF/OF/AF cleared, PF/ZF/SF derived from the result) using the shared
//  exu_result_t result interface.
// ----------------------------------------------------------------------------
//  Description:
//  Computes the bitwise complement of the OR of the first operand and the
//  selected second operand.
//
//  The result and flag fields are driven combinationally.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_nor (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    output exu_result_t         o_result // Computed result
);

    wire logic [31: 0] operand1 = i_src1_data;
    logic [31: 0] operand2;
    logic [31: 0] result;

    assign operand2 = exu_select_src2(i_has_imm, i_immediate, i_src2_data);
    assign result   = ~(operand1 | operand2);

    assign o_result.result           = result;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = compute_pf(result);
    assign o_result.af               = 1'b0;
    assign o_result.zf               = compute_zf(result);
    assign o_result.sf               = compute_sf(result);
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
