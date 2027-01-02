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
//  File       : exu_mmx_psubsb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSUBSB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 8 lanes of 8 bits. Independent
//  subtraction of the second lane from the first is performed in each lane.
//  Each lane is clamped to the signed range.
//
//  Intel Intrinsics Guide reference: _mm_subs_pi8 (PSUBSB).
// ============================================================================

module exu_mmx_psubsb (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [ 7: 0] s8_a;
    logic signed [ 7: 0] s8_b;
    logic signed [ 8: 0] s8_diff;

    function automatic logic [ 7: 0] f_sat_s8(input logic signed [32: 0] val);
        if (val > 33'sd127)
            f_sat_s8 = 8'h7F;
        else if (val < -33'sd128)
            f_sat_s8 = 8'h80;
        else
            f_sat_s8 = val[ 7: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        s8_a     = 8'sd0;
        s8_b     = 8'sd0;
        s8_diff  = 9'sd0;
        for (int i = 0; i < 8; i++) begin
            s8_a               = $signed(i_src1[i*8 +: 8]);
            s8_b               = $signed(i_src2[i*8 +: 8]);
            s8_diff            = s8_a - s8_b;
            o_result[i*8 +: 8] = f_sat_s8({{24{s8_diff[8]}}, s8_diff});
        end
    end

endmodule
