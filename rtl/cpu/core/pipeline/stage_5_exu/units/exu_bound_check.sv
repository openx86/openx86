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
//  File       : exu_bound_check.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Signed BOUND range check.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_word, i_value, i_lower and i_upper.
//
//  The output interface includes o_outside.
// ============================================================================

module exu_bound_check (
    input  logic         i_word, // Word
    input  logic [31: 0] i_value, // Value
    input  logic [31: 0] i_lower, // Lower
    input  logic [31: 0] i_upper, // Upper
    output logic         o_outside // Outside
);

    assign o_outside = i_word ?
        (($signed(i_value[15: 0]) < $signed(i_lower[15: 0])) ||
         ($signed(i_value[15: 0]) > $signed(i_upper[15: 0]))) :
        (($signed(i_value) < $signed(i_lower)) || ($signed(i_value) > $signed(i_upper)));
endmodule
