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
//  File       : exu_alu_mul.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MUL execution unit performing unsigned multiplication in one-operand and
//  multi-operand forms.
// ----------------------------------------------------------------------------
//  Description:
//  Multiplies the two unsigned input operands to form a double width product.
//
//  The low and high halves are exposed separately. The upper half determines
//  whether the product fits in the lower half.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_mul (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    output exu_result_t         o_result, // Computed result
    output logic        [31: 0] o_result_high // Result high
);

    wire logic [31: 0] operand1 = i_src1_data;
    wire logic [31: 0] operand2 = i_src2_data;
    logic [63: 0] result;
    wire logic [31: 0] result_low = result[31: 0];
    wire logic [31: 0] result_high = result[63: 32];
    wire logic         result_high_nonzero = (result_high != 32'd0);

    assign result = operand1 * operand2;

    assign o_result.result           = result_low;
    assign o_result_high              = result_high;
    assign o_result.cf               = result_high_nonzero;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = result_high_nonzero;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
