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
//  File       : exu_mmx_pmullw.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PMULLW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  Corresponding 16-bit lanes are multiplied. The low 16 bits of each product
//  are retained in the result.
//
//  Intel Intrinsics Guide reference: _mm_mullo_pi16 (PMULLW).
// ============================================================================

module exu_mmx_pmullw (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic [31: 0] mul_tmp;

    always_comb begin
        o_result = 64'd0;
        mul_tmp  = 32'd0;
        for (int i = 0; i < 4; i++) begin
            mul_tmp              = i_src1[i*16 +: 16] * i_src2[i*16 +: 16];
            o_result[i*16 +: 16] = mul_tmp[15: 0];
        end
    end

endmodule
