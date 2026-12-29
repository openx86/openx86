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
//  File       : exu_misc_aam.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  AAM miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; aam_remainder =
//  al_in % 8'd10.
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_aam (
    input  logic        [31: 0] i_src1_data,
    output exu_result_t         o_result
);

    logic [ 7: 0] al_in;
    logic [ 7: 0] aam_remainder;

    assign al_in         = i_src1_data[ 7: 0];
    assign aam_remainder = al_in % 8'd10;

    always_comb begin
        o_result = '0;
        // AH := AL / 10; AL := AL % 10 (imm default 0x0A)
        o_result.result = {16'h0, al_in / 8'd10, aam_remainder};
        o_result.zf     = (aam_remainder == 8'h00);
        o_result.sf     = 1'b0;
    end

endmodule
