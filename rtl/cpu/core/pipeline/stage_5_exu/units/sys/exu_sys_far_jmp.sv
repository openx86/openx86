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
//  File       : exu_sys_far_jmp.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FAR_JMP system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_agu_addr, i_displacement, i_cr0_data,
//  i_immediate, i_mem_access, i_misc_load_pending_r and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_far_jmp (
    input  logic                    [31: 0] i_agu_addr, // Address generation unit address
    input  logic                    [31: 0] i_displacement, // Displacement
    input  logic                    [31: 0] i_cr0_data, // CR0 data
    input  logic                    [31: 0] i_immediate, // Immediate
    input  logic                            i_mem_access, // Memory access
    input  logic                            i_misc_load_pending_r, // Misc load pending read
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect                  = '0;
        o_effect.new_zf           = i_zf;
        o_effect.seg_load_op_type = 2'b01;
        if (i_mem_access) begin
            if (~i_misc_load_pending_r) begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = 1'b1;
                o_effect.mem_write_enable = 1'b0;
            end
        end else begin
            o_effect.seg_load_valid        = 1'b1;
            o_effect.seg_load_far_offset   = i_displacement;
            o_effect.seg_load_far_selector = i_immediate[23: 8];
            // Real-mode far JMP writes CS:EIP here. After PE=1 the
            // segment_load_unit owns CS+EIP (descriptor load).
            if (~i_cr0_data[0]) begin
                o_effect.mov_seg_real_enable   = 1'b1;
                o_effect.mov_seg_real_index    = `sreg_index_CS;
                o_effect.mov_seg_real_selector = i_immediate[23: 8];
                o_effect.write_ip              = 1'b1;
                o_effect.ip_data               = i_displacement;
            end
        end
    end

endmodule
