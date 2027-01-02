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
//  File       : exu_mmx_punpckldq.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PUNPCKLDQ execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation takes 32-bit elements from the lower halves of both operands
//  and alternates elements from the first and second operands in the 64-bit
//  result.
//
//  Intel Intrinsics Guide reference: _mm_unpacklo_pi32 (PUNPCKLDQ).
// ============================================================================

module exu_mmx_punpckldq (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    always_comb begin
        o_result         = 64'd0;
        o_result[31:  0] = i_src1[31: 0];
        o_result[63: 32] = i_src2[31: 0];
    end

endmodule
