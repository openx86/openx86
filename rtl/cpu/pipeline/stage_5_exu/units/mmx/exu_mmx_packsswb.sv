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
//  File       : exu_mmx_packsswb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PACKSSWB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The signed 16-bit elements from both operands are narrowed to 8 bits and
//  packed into the result. Values outside the signed destination range are
//  clamped to its limits.
//
//  Intel Intrinsics Guide reference: _mm_packs_pi16 (PACKSSWB).
// ============================================================================

module exu_mmx_packsswb (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [15: 0] s16_a;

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
        s16_a    = 16'sd0;
        for (int i = 0; i < 4; i++) begin
            s16_a                  = $signed(i_src1[i*16 +: 16]);
            o_result[i*8 +: 8]     = f_sat_s8({{17{s16_a[15]}}, s16_a});
            s16_a                  = $signed(i_src2[i*16 +: 16]);
            o_result[(i+4)*8 +: 8] = f_sat_s8({{17{s16_a[15]}}, s16_a});
        end
    end

endmodule
