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
//  File       : exu_mmx_psrlq.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRLQ execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 64-bit lane right by the count supplied by the
//  second operand, using zero fill. Counts at or above the lane width produce
//  the corresponding fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_srl_si64 (PSRLQ).
// ============================================================================

module exu_mmx_psrlq (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic [ 7: 0] shamt;
    logic [63: 0] sh64;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        sh64     = 64'd0;
        shamt    = (|i_src2[63: 8]) ? 8'hff : i_src2[7: 0];
        sh64     = i_src1;
        if (shamt >= 8'd64)
            o_result = 64'd0;
        else
            o_result = sh64 >> shamt[5: 0];
    end

endmodule
