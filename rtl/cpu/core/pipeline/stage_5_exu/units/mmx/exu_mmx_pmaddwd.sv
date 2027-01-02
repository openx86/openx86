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
//  File       : exu_mmx_pmaddwd.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PMADDWD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  Signed 16-bit lane pairs are multiplied to obtain 32-bit products. Adjacent
//  products are added to form each 32-bit result lane.
//
//  Intel Intrinsics Guide reference: _mm_madd_pi16 (PMADDWD).
// ============================================================================

module exu_mmx_pmaddwd (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic signed [31: 0] pmadd_tmp;
    logic signed [32: 0] pmadd_acc;

    always_comb begin
        o_result  = 64'd0;
        s16_a     = 16'sd0;
        s16_b     = 16'sd0;
        pmadd_tmp = 32'sd0;
        pmadd_acc = 33'sd0;
        for (int i = 0; i < 2; i++) begin
            pmadd_acc = 33'sd0;
            for (int j = 0; j < 2; j++) begin
                s16_a     = $signed(i_src1[(i*2+j)*16 +: 16]);
                s16_b     = $signed(i_src2[(i*2+j)*16 +: 16]);
                pmadd_tmp = s16_a * s16_b;
                pmadd_acc = pmadd_acc + {{1{pmadd_tmp[31]}}, pmadd_tmp};
            end
            o_result[i*32 +: 32] = pmadd_acc[31: 0];
        end
    end

endmodule
