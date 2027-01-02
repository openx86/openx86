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
//  File       : exu_branch_loopne.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  LOOPNE count branch.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_count_zero, i_dec_zero, i_zf and i_dec.
//
//  The output interface includes o_taken, o_count_we and o_count.
//
//  Continuous assignments include o_taken = !i_dec_zero && !i_zf; o_count_we =
//  1'b1; o_count = i_dec.
// ============================================================================

module exu_branch_loopne (
    input  logic         i_count_zero, // Count zero
    input  logic         i_dec_zero, // Decode zero
    input  logic         i_zf, // Zero flag
    input  logic [31: 0] i_dec, // Decode
    output logic         o_taken, // Taken
    output logic         o_count_we, // Count write enable
    output logic [31: 0] o_count // Current count
);

    assign o_taken    = !i_dec_zero && !i_zf;
    assign o_count_we = 1'b1;
    assign o_count    = i_dec;

endmodule
