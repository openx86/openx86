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
//  File       : exu_sys_arpl.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  ARPL system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_arpl (
    input  logic                    [31: 0] i_src1_data, // Source 1 data
    input  logic                    [31: 0] i_src2_data, // Source 2 data
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    wire logic cond_i_src1_data_lt = i_src1_data[1: 0] < i_src2_data[1: 0];

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (cond_i_src1_data_lt) begin
            o_effect.tmp_result = {i_src1_data[31: 16], i_src1_data[15: 2], i_src2_data[1: 0]};
            o_effect.new_zf     = 1'b1;
        end else begin
            o_effect.tmp_result = i_src1_data;
            o_effect.new_zf     = 1'b0;
        end
        o_effect.write_gpr   = 1'b1;
        o_effect.write_flags = 1'b1;
    end

endmodule
