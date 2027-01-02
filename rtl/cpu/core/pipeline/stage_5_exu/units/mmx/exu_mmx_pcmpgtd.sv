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
//  File       : exu_mmx_pcmpgtd.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PCMPGTD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation compares corresponding 32-bit lanes for signed greater-than,
//  with the first lane compared against the second. Each matching lane becomes
//  all ones; each other lane becomes zero.
//
//  Intel Intrinsics Guide reference: _mm_cmpgt_pi32 (PCMPGTD).
// ============================================================================

module exu_mmx_pcmpgtd (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [31: 0] s32_a;
    logic signed [31: 0] s32_b;

    always_comb begin
        o_result = 64'd0;
        s32_a    = 32'sd0;
        s32_b    = 32'sd0;
        for (int i = 0; i < 2; i++) begin
            s32_a                = $signed(i_src1[i*32 +: 32]);
            s32_b                = $signed(i_src2[i*32 +: 32]);
            o_result[i*32 +: 32] = (s32_a > s32_b) ? 32'hFFFF_FFFF : 32'h0000_0000;
        end
    end

endmodule
