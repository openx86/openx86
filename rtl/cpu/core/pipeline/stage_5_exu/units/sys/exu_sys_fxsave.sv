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
//  File       : exu_sys_fxsave.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FXSAVE system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The instruction saves the processor floating-point and related register
//  state in a memory image. This unit checks the required address alignment
//  and issues the corresponding memory request; misalignment reports a general
//  protection exception.
//
//  Intel Intrinsics Guide reference: _fxsave (FXSAVE).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_fxsave (
    input  logic                    [31: 0] i_agu_addr, // Address generation unit address
    input  logic                            i_fx_restore, // Fx restore
    input  logic                            i_load_pending_r, // Load pending read
    input  logic                            i_mem_op_complete_eff, // Effective memory operation completion indication
    input  logic                    [31: 0] i_fx_save_word, // Fx save word
    input  logic                            i_zf, // Zero flag
    output exu_misc_system_effect_t         o_effect // Architectural effects of the system instruction
);

    wire logic cond_i_agu_addr_ne = i_agu_addr[3: 0] != 4'd0;

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (cond_i_agu_addr_ne) begin
            o_effect.exc_gp_valid = 1'b1;
        end else begin
            o_effect.mem_address      = i_agu_addr;
            o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
            o_effect.mem_write_enable = !i_fx_restore;
            o_effect.mem_write_data   = i_fx_save_word;
        end
    end

endmodule
