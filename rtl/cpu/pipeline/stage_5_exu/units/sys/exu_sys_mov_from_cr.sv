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
//  File       : exu_sys_mov_from_cr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MOV_FROM_CR system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cr0_data, i_cr2_data, i_cr3_data,
//  i_cr4_data, i_eee and i_zf.
//
//  The output interface includes o_effect.
//
//  Selection logic uses case decoding on i_eee[2: 0].
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_mov_from_cr (
    input  logic                    [31: 0] i_cr0_data, // CR0 data
    input  logic                    [31: 0] i_cr2_data, // Cr2 data
    input  logic                    [31: 0] i_cr3_data, // CR3 data
    input  logic                    [31: 0] i_cr4_data, // CR4 data
    input  logic                    [2: 0]  i_eee, // Eee
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        unique case (i_eee[2: 0])
            3'd0   : o_effect.tmp_result = i_cr0_data;
            3'd2   : o_effect.tmp_result = i_cr2_data;
            3'd3   : o_effect.tmp_result = i_cr3_data;
            3'd4   : o_effect.tmp_result = i_cr4_data;
            default: o_effect.tmp_result = 32'h0;
        endcase
        o_effect.write_gpr  = 1'b1;
    end

endmodule
