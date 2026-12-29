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
//  File       : exu_x87_compare.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Shared x87 comparison datapath.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0, i_operand, i_active and i_quiet.
//
//  The output interface includes o_unordered, o_equal, o_less and
//  o_exceptions.
//
//  Continuous assignments include local_compare_nan_lhs = i_st0[78: 64] ==
//  15'h7fff && i_st0[63] && (|i_st0[62: 0]); local_compare_nan_rhs =
//  i_operand[78: 64] == 15'h7fff && i_operand[63] && (|i_operand[62: 0]);
//  local_compare_bad_lhs = i_st0[78: 64] != 15'd0 && !i_st0[63];
//  local_compare_bad_rhs = i_operand[78: 64] != 15'd0 && !i_operand[63];
//  local_compare_lhs = (i_st0[78: 64] == 15'd0 && i_st0[63]) ? {i_st0[79],
//  15'd1, i_st0[63: 0]} : i_st0.
// ============================================================================

module exu_x87_compare (
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_operand,
    input  logic         i_active,
    input  logic         i_quiet,
    output logic         o_unordered,
    output logic         o_equal,
    output logic         o_less,
    output logic [5: 0]  o_exceptions
);

    logic local_compare_nan_lhs;
    logic local_compare_nan_rhs;
    logic local_compare_bad_lhs;
    logic local_compare_bad_rhs;
    logic [79: 0] local_compare_lhs;
    logic [79: 0] local_compare_rhs;

    assign local_compare_nan_lhs = i_st0[78: 64] == 15'h7fff &&
                             i_st0[63] && (|i_st0[62: 0]);
    assign local_compare_nan_rhs = i_operand[78: 64] == 15'h7fff &&
                             i_operand[63] && (|i_operand[62: 0]);
    assign local_compare_bad_lhs = i_st0[78: 64] != 15'd0 && !i_st0[63];
    assign local_compare_bad_rhs = i_operand[78: 64] != 15'd0 && !i_operand[63];
    assign o_unordered           = local_compare_nan_lhs || local_compare_nan_rhs || local_compare_bad_lhs || local_compare_bad_rhs;
    assign local_compare_lhs     = (i_st0[78: 64] == 15'd0 && i_st0[63]) ?
                         {i_st0[79], 15'd1, i_st0[63: 0]} : i_st0;
    assign local_compare_rhs = (i_operand[78: 64] == 15'd0 && i_operand[63]) ?
                         {i_operand[79], 15'd1, i_operand[63: 0]} : i_operand;
    assign o_equal = (local_compare_lhs == local_compare_rhs) ||
                           ((local_compare_lhs[78: 0] == 79'd0) && (local_compare_rhs[78: 0] == 79'd0));
    assign o_less = (local_compare_lhs[79] != local_compare_rhs[79]) ?
                          (local_compare_lhs[79] && !o_equal) :
                          (local_compare_lhs[79] ? local_compare_lhs[78: 0] > local_compare_rhs[78: 0] :
                                            local_compare_lhs[78: 0] < local_compare_rhs[78: 0]);
    always_comb begin
        o_exceptions = 6'd0;
        if (i_active) begin
            if (o_unordered)
                o_exceptions[0] = !i_quiet || local_compare_bad_lhs || local_compare_bad_rhs ||
                                        (local_compare_nan_lhs && !i_st0[62]) ||
                                        (local_compare_nan_rhs && !i_operand[62]);
            else
                o_exceptions[1] = ((i_st0[78: 64] == 15'd0) && (|i_st0[63: 0])) ||
                                        ((i_operand[78: 64] == 15'd0) && (|i_operand[63: 0]));
        end
    end

endmodule
