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
//  File       : exu_data_xadd_lane.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  XADD width-aware execution.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_a, i_b, i_byte, i_word and i_sign_index.
//
//  The output interface includes o_result and o_equal.
//
//  Continuous assignments include o_equal = i_a == i_b; arithmetic = {1'b0,
//  i_a} + {1'b0, i_b}.
// ============================================================================

`include "exu_common.h.sv"

module exu_data_xadd_lane (
    input  logic        [31: 0] i_a, // Address
    input  logic        [31: 0] i_b, // Operand B
    input  logic                i_byte, // Byte
    input  logic                i_word, // Word
    input  logic        [4: 0]  i_sign_index, // Sign index
    output exu_result_t         o_result, // Computed result
    output logic                o_equal // Equal
);

    logic [32: 0] arithmetic;

    assign arithmetic = {1'b0, i_a} + {1'b0, i_b};
    assign o_equal    = i_a == i_b;

    always_comb begin
        o_result        = '0;
        o_result.result = arithmetic[31: 0];
        o_result.cf     = (i_byte ? arithmetic[8] : i_word ? arithmetic[16] : arithmetic[32]);
        o_result.pf     = compute_pf(arithmetic[31: 0]);
        o_result.af     = i_a[4] ^ i_b[4] ^ arithmetic[4];
        o_result.zf     = i_byte ? arithmetic[7: 0] == 8'h00 :
                      i_word ? arithmetic[15: 0] == 16'h0000 : arithmetic[31: 0] == 32'd0;
        o_result.sf = arithmetic[{1'b0, i_sign_index}];
        o_result.of = (i_a[i_sign_index] == i_b[i_sign_index]) &&
                      (arithmetic[{1'b0, i_sign_index}] != i_a[i_sign_index]);
    end
endmodule
