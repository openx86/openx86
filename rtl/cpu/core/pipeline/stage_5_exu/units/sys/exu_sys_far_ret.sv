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
//  File       : exu_sys_far_ret.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FAR_RET system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_far_ret_disp_adjust, i_far_ret_real,
//  i_gpr_esp and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_far_ret (
    input  logic                    [31: 0] i_far_ret_disp_adjust, // Far return displacement adjust
    input  logic                            i_far_ret_real, // Far return real
    input  logic                    [31: 0] i_gpr_esp, // General-purpose register esp
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (i_far_ret_real) begin
            o_effect.mem_address = {16'h0, i_gpr_esp[15: 0]};
            o_effect.mem_valid   = 1'b1;
        end else begin
            o_effect.seg_load_valid        = 1'b1;
            o_effect.seg_load_op_type      = 2'b11;
            o_effect.seg_load_far_offset   = i_gpr_esp;
            o_effect.far_ret_new_esp       = i_gpr_esp + i_far_ret_disp_adjust + 32'd8;
            o_effect.far_ret_new_esp_valid = 1'b1;
        end
    end

endmodule
