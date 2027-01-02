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
//  File       : exu_mmx_paddusb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PADDUSB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 8 lanes of 8 bits. Independent
//  addition is performed in each lane. Each lane is clamped to the unsigned
//  range.
//
//  Intel Intrinsics Guide reference: _mm_adds_pu8 (PADDUSB).
// ============================================================================

module exu_mmx_paddusb (
    input  logic [63: 0] i_src1, // Source 1
    input  logic [63: 0] i_src2, // Source 2
    output logic [63: 0] o_result // Computed result
);

    logic [ 8: 0] u8_sum;

    function automatic logic [ 7: 0] f_sat_us8(input logic [ 8: 0] val);
        if (val[8])
            f_sat_us8 = 8'hFF;
        else
            f_sat_us8 = val[7: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        u8_sum   = 9'd0;
        for (int i = 0; i < 8; i++) begin
            u8_sum             = {1'b0, i_src1[i*8 +: 8]} + {1'b0, i_src2[i*8 +: 8]};
            o_result[i*8 +: 8] = f_sat_us8(u8_sum);
        end
    end

endmodule
