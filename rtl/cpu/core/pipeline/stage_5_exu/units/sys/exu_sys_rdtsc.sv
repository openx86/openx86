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
//  File       : exu_sys_rdtsc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  RDTSC system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  RDTSC reads the processor time-stamp counter. This unit forwards the low 32
//  bits of the supplied value and requests a general protection exception when
//  the access check fails.
//
//  Intel Intrinsics Guide reference: _rdtsc (RDTSC).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_rdtsc (
    input  logic                            i_rdtsc_access_fault, // Rdtsc access fault
    input  logic                    [63: 0] i_tsc_value, // Tsc value
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect              = '0;
        o_effect.new_zf       = i_zf;
        o_effect.tmp_result   = i_tsc_value[31: 0];
        o_effect.write_gpr    = !i_rdtsc_access_fault;
        o_effect.exc_gp_valid = i_rdtsc_access_fault;
    end

endmodule
