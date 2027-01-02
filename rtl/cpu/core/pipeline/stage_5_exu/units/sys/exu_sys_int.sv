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
//  File       : exu_sys_int.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  INT system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_displacement, i_has_disp, i_eip, i_of,
//  i_immediate and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_int (
    input  logic                    [31: 0] i_displacement, // Displacement
    input  logic                            i_has_disp, // Has displacement
    input  logic                    [31: 0] i_eip, // Instruction pointer
    input  logic                            i_of, // Overflow flag
    input  logic                    [31: 0] i_immediate, // Immediate
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect                     = '0;
        o_effect.new_zf              = i_zf;
        o_effect.software_int_valid  = !i_immediate[31] || i_of;
        o_effect.software_int_vector = i_immediate[15: 8];
        // Return EIP from decode (insn_eip+len); fall back to i_eip
        o_effect.software_int_eip    = i_has_disp ? i_displacement : i_eip;
    end

endmodule
