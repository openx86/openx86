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
//  File       : exu_sys_sysenter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SYSENTER system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_fast_seg_allowed, i_msr_sysenter_eip,
//  i_msr_sysenter_esp and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_sysenter (
    input  logic                            i_fast_seg_allowed, // Fast segment allowed
    input  logic                    [31: 0] i_msr_sysenter_eip, // MSR sysenter instruction pointer
    input  logic                    [31: 0] i_msr_sysenter_esp, // MSR sysenter esp
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (i_fast_seg_allowed) begin
            o_effect.tmp_result  = i_msr_sysenter_esp;
            o_effect.write_gpr   = 1'b1;
            o_effect.write_ip    = 1'b1;
            o_effect.ip_data     = i_msr_sysenter_eip;
            o_effect.write_flags = 1'b1;
        end else begin
            o_effect.exc_gp_valid = 1'b1;
            o_effect.write_gpr    = 1'b0;
            o_effect.write_ip     = 1'b0;
        end
    end

endmodule
