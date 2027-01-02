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
//  File       : exu_data_exchange.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select width-aware XADD and CMPXCHG arithmetic results.
// ----------------------------------------------------------------------------
//  Description:
//  The selected arithmetic operation provides status flags and the equality
//  comparison. All outputs are combinational.
// ============================================================================

`include "exu_common.h.sv"

module exu_data_exchange (
    input  logic         i_compare,
    input  logic [31: 0] i_a,
    input  logic [31: 0] i_b,
    input  logic         i_byte,
    input  logic         i_word,
    input  logic [4: 0]  i_sign_index,
    output exu_result_t  o_result,
    output logic         o_equal
);
    exu_result_t add_result, compare_result;
    logic compare_equal;
    exu_data_xadd_lane u_add (
        .i_a          (i_a),
        .i_b          (i_b),
        .i_byte       (i_byte),
        .i_word       (i_word),
        .i_sign_index (i_sign_index),
        .o_result     (add_result),
        .o_equal      ()
    );
    exu_data_cmpxchg_lane u_compare (
        .i_a          (i_a),
        .i_b          (i_b),
        .i_byte       (i_byte),
        .i_word       (i_word),
        .i_sign_index (i_sign_index),
        .o_result     (compare_result),
        .o_equal      (compare_equal)
    );
    assign o_result = i_compare ? compare_result : add_result;
    assign o_equal  = compare_equal;
endmodule
