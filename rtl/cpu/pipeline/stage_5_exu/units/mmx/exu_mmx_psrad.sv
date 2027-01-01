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
//  File       : exu_mmx_psrad.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRAD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 32-bit lane right by the count supplied by the
//  second operand, using sign extension. Counts at or above the lane width
//  produce the corresponding fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_sra_pi32 (PSRAD).
// ============================================================================

module exu_mmx_psrad (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic [ 7: 0] shamt;
    logic signed [31: 0] s32_a;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        s32_a    = 32'sd0;
        shamt    = (|i_src2[63: 8]) ? 8'hff : i_src2[7: 0];
        for (int i = 0; i < 2; i++) begin
            s32_a = $signed(i_src1[i*32 +: 32]);
            if (shamt >= 8'd32)
                o_result[i*32 +: 32] = {32{s32_a[31]}};
            else
                o_result[i*32 +: 32] = s32_a >>> shamt[4: 0];
        end
    end

endmodule
