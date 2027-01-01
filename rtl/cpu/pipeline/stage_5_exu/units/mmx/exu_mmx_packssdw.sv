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
//  File       : exu_mmx_packssdw.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PACKSSDW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The signed 32-bit elements from both operands are narrowed to 16 bits and
//  packed into the result. Values outside the signed destination range are
//  clamped to its limits.
//
//  Intel Intrinsics Guide reference: _mm_packs_pi32 (PACKSSDW).
// ============================================================================

module exu_mmx_packssdw (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [31: 0] s32_a;

    function automatic logic [15: 0] f_sat_s16(input logic signed [32: 0] val);
        if (val > 33'sd32767)
            f_sat_s16 = 16'h7FFF;
        else if (val < -33'sd32768)
            f_sat_s16 = 16'h8000;
        else
            f_sat_s16 = val[15: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        s32_a    = 32'sd0;
        for (int i = 0; i < 2; i++) begin
            s32_a                    = $signed(i_src1[i*32 +: 32]);
            o_result[i*16 +: 16]     = f_sat_s16({s32_a[31], s32_a});
            s32_a                    = $signed(i_src2[i*32 +: 32]);
            o_result[(i+2)*16 +: 16] = f_sat_s16({s32_a[31], s32_a});
        end
    end

endmodule
