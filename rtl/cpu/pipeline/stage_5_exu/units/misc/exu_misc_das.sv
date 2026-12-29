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
//  File       : exu_misc_das.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  DAS miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_af and i_cf.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; af_in = i_af;
//  cf_in = i_cf; al_nibble_gt9 = (al_in[ 3: 0] > 4'h9); al_gt99 = (al_in >
//  8'h99).
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_das (
    input  logic        [31: 0] i_src1_data,
    input  logic                i_af,
    input  logic                i_cf,
    output exu_result_t         o_result
);

    logic [ 7: 0] al_in;
    logic [ 7: 0] al_adj;
    logic         af_in;
    logic         cf_in;
    logic         al_nibble_gt9;
    logic         al_gt99;

    assign al_in         = i_src1_data[ 7: 0];
    assign af_in         = i_af;
    assign cf_in         = i_cf;
    assign al_nibble_gt9 = (al_in[ 3: 0] > 4'h9);
    assign al_gt99       = (al_in > 8'h99);

    always_comb begin
        o_result = '0;
        al_adj   = al_in;
        if (al_nibble_gt9 | af_in) begin
            al_adj      = al_in - 8'h06;
            o_result.af = 1'b1;
        end
        if (al_gt99 | cf_in) begin
            al_adj      = al_adj - 8'h60;
            o_result.cf = 1'b1;
        end
        o_result.result = {24'h0, al_adj};
        o_result.sf     = al_adj[7];
        o_result.zf     = (al_adj == 8'h00);
    end

endmodule
