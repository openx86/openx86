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
//  File       : exu_misc_aas.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  AAS miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data and i_af.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; ah_in =
//  i_src1_data[15: 8]; af_in = i_af; al_nibble_gt9 = (al_in[ 3: 0] > 4'h9).
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_aas (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic                i_af, // Auxiliary carry flag
    output exu_result_t         o_result // Computed result
);

    wire logic [ 7: 0] al_in = i_src1_data[ 7: 0];
    wire logic [ 7: 0] ah_in = i_src1_data[15: 8];
    logic [ 7: 0] al_adj;
    wire logic         af_in = i_af;
    wire logic         al_nibble_gt9 = (al_in[ 3: 0] > 4'h9);


    wire logic cond_al_nibble_gt9_reduced = |(al_nibble_gt9 | af_in);

    always_comb begin
        o_result = '0;
        al_adj   = al_in;
        if (cond_al_nibble_gt9_reduced) begin
            al_adj          = al_in - 8'h06;
            o_result.result = {16'h0, ah_in - 8'h01, {4'h0, al_adj[ 3: 0]}};
            o_result.af     = 1'b1;
            o_result.cf     = 1'b1;
        end else begin
            o_result.result = {16'h0, ah_in, {4'h0, al_in[ 3: 0]}};
        end
    end

endmodule
