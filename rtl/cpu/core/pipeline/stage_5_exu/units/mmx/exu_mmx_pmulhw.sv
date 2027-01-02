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
//  File       : exu_mmx_pmulhw.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PMULHW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  Corresponding signed 16-bit lanes are multiplied. The upper 16 bits of each
//  32-bit product form the result lanes.
//
//  Intel Intrinsics Guide reference: _mm_mulhi_pi16 (PMULHW).
// ============================================================================

module exu_mmx_pmulhw (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic signed [31: 0] s32_a;

    always_comb begin
        o_result = 64'd0;
        s16_a    = 16'sd0;
        s16_b    = 16'sd0;
        s32_a    = 32'sd0;
        for (int i = 0; i < 4; i++) begin
            s16_a                = $signed(i_src1[i*16 +: 16]);
            s16_b                = $signed(i_src2[i*16 +: 16]);
            s32_a                = s16_a * s16_b;
            o_result[i*16 +: 16] = s32_a[31: 16];
        end
    end

endmodule
