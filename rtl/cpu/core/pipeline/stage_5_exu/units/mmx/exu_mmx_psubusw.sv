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
//  File       : exu_mmx_psubusw.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSUBUSW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 4 lanes of 16 bits. Independent
//  subtraction of the second lane from the first is performed in each lane.
//  Each lane is clamped to the unsigned range.
//
//  Intel Intrinsics Guide reference: _mm_subs_pu16 (PSUBUSW).
// ============================================================================

module exu_mmx_psubusw (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    always_comb begin
        o_result = 64'd0;
        for (int i = 0; i < 4; i++) begin
            if (i_src1[i*16 +: 16] > i_src2[i*16 +: 16])
                o_result[i*16 +: 16] = i_src1[i*16 +: 16] - i_src2[i*16 +: 16];
            else
                o_result[i*16 +: 16] = 16'h0000;
        end
    end

endmodule
