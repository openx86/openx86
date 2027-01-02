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
//  File       : exu_sys_out.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  OUT system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_immediate, i_load_pending_r,
//  i_mem_op_complete_eff, i_src1_data, i_src2_data and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_out (
    input  logic                    [31: 0] i_immediate, // Immediate
    input  logic                            i_load_pending_r, // Load pending read
    input  logic                            i_mem_op_complete_eff, // Effective memory operation completion indication
    input  logic                    [31: 0] i_src1_data, // Source 1 data
    input  logic                    [31: 0] i_src2_data, // Source 2 data
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect                = '0;
        o_effect.new_zf         = i_zf;
        o_effect.data_io_access = 1'b1;
        o_effect.mem_address    = i_immediate[31] ?
                           {16'h0, i_src1_data[15: 0]} :
                           {24'h0, i_immediate[15: 8]};
        o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
        o_effect.mem_write_enable = 1'b1;
        o_effect.mem_write_data   = i_src2_data;
    end

endmodule
