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
//  File       : exu_alu_cmp.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CMP execution unit performing a sized subtraction solely to generate status
//  flags without writing a destination.
// ----------------------------------------------------------------------------
//  Description:
//  Compares the operands by subtracting the selected second operand from the
//  first.
//
//  The byte and word forms zero extend the operands before subtraction. The
//  sign flag selects the bit corresponding to the operand width. The result
//  field is zero because the comparison only supplies flags.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_cmp (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    input  logic        [1: 0]  i_mem_size, // Memory size
    output exu_result_t         o_result // Computed result
);

    wire logic [31: 0] operand1_raw = i_src1_data;
    logic [31: 0] operand2_raw;
    logic [31: 0] operand1;
    logic [31: 0] operand2;
    logic [31: 0] result;

    assign operand2_raw = exu_select_src2(i_has_imm, i_immediate, i_src2_data);

    // Functional block: Zero/sign-extend the raw CMP operands to the selected operand width.
    always_comb begin
        unique case (i_mem_size)
            2'b00: begin
                operand1 = {24'h0, operand1_raw[7: 0]};
                operand2 = {24'h0, operand2_raw[7: 0]};
            end
            2'b01: begin
                operand1 = {16'h0, operand1_raw[15: 0]};
                operand2 = {16'h0, operand2_raw[15: 0]};
            end
            default: begin
                operand1 = operand1_raw;
                operand2 = operand2_raw;
            end
        endcase
    end

    assign result = operand1 - operand2;

    assign o_result.result           = 32'd0;
    assign o_result.cf               = compute_cf_sub(operand1, operand2);
    assign o_result.pf               = compute_pf(result);
    assign o_result.af               = compute_af(operand1, operand2, 1'b1);
    assign o_result.zf               = compute_zf(result);
    assign o_result.sf               = (i_mem_size == 2'b00) ? result[7] :
                                       (i_mem_size == 2'b01) ? result[15] : result[31];
    assign o_result.of               = compute_of_sub(operand1, operand2);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
