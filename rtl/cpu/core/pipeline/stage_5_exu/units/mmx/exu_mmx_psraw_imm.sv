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
//  File       : exu_mmx_psraw_imm.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRAW_IMM execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 16-bit lane right by the immediate count, using
//  sign extension. Counts at or above the lane width produce the corresponding
//  fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_srai_pi16 (PSRAW).
// ============================================================================

module exu_mmx_psraw_imm (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [7: 0]  i_imm8, // Imm8
    output logic [63: 0] o_result // Computed result
);

    logic [ 7: 0] shamt;
    logic signed [15: 0] s16_a;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        s16_a    = 16'sd0;
        shamt    = i_imm8;
        for (int i = 0; i < 4; i++) begin
            s16_a = $signed(i_src1[i*16 +: 16]);
            if (shamt >= 8'd16)
                o_result[i*16 +: 16] = {16{s16_a[15]}};
            else
                o_result[i*16 +: 16] = s16_a >>> shamt[3: 0];
        end
    end

endmodule
