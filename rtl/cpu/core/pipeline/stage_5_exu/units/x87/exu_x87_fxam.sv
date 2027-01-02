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
//  File       : exu_x87_fxam.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Classify the x87 stack top.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_tag and i_st0.
//
//  The output interface includes o_class.
// ============================================================================

module exu_x87_fxam (
    input  logic         i_tag, // Tag
    input  logic [79: 0] i_st0, // Value of x87 stack register ST0
    output logic [2: 0]  o_class // Class
);

    wire logic exponent_zero = i_st0[78: 64] == 15'd0;
    wire logic exponent_all_ones = i_st0[78: 64] == 15'h7fff;

    always_comb begin
        o_class = ((|(!i_tag)) === 1'b1)                    ? 3'b101                            :
                  ((|(exponent_zero)) === 1'b1)    ? (|i_st0[63: 0]) ? 3'b110 : 3'b100 :
                  ((|(!i_st0[63])) === 1'b1)                ? 3'b000                            :
                  ((|(exponent_all_ones)) === 1'b1) ? (|i_st0[62: 0]) ? 3'b001 : 3'b011 :
                                                              3'b010;
    end

endmodule
