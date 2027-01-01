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
//  File       : exu_string_compare.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Width-aware string comparison.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_lhs, i_rhs and i_size.
//
//  The output interface includes o_result.
//
//  Selection logic uses case decoding on i_size.
//
//  Continuous assignments include difference = lhs - rhs; nibble_difference =
//  {1'b0, lhs[3: 0]} - {1'b0, rhs[3: 0]}.
// ============================================================================

`include "exu_common.h.sv"

module exu_string_compare (
    input  logic        [31: 0] i_lhs, // Lhs
    input  logic        [31: 0] i_rhs, // Rhs
    input  logic        [1: 0]  i_size, // Size
    output exu_result_t         o_result // Computed result
);

    logic [31: 0] lhs;
    logic [31: 0] rhs;
    logic [31: 0] difference;
    logic [ 4: 0] sign_index;
    wire logic [ 4: 0] nibble_difference = {1'b0, lhs[3: 0]} - {1'b0, rhs[3: 0]};

    always_comb begin
        case (i_size)
            2'b00: begin
                lhs        = {24'd0, i_lhs[7: 0]};
                rhs        = {24'd0, i_rhs[7: 0]};
                sign_index = 5'd7;
            end
            2'b01: begin
                lhs        = {16'd0, i_lhs[15: 0]};
                rhs        = {16'd0, i_rhs[15: 0]};
                sign_index = 5'd15;
            end
            default: begin
                lhs        = i_lhs;
                rhs        = i_rhs;
                sign_index = 5'd31;
            end
        endcase
    end

    assign difference        = lhs - rhs;

    always_comb begin
        o_result        = '0;
        o_result.result = difference;
        o_result.cf     = lhs < rhs;
        o_result.pf     = compute_pf(difference);
        o_result.af     = nibble_difference[4];
        o_result.zf     = difference == 32'd0;
        o_result.sf     = difference[sign_index];
        o_result.of     = (lhs[sign_index] != rhs[sign_index]) &&
                      (difference[sign_index] != lhs[sign_index]);
    end
endmodule
