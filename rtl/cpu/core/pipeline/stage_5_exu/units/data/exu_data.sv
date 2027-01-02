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
//  File       : exu_data.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute data operations and select the result for the decoded opcode.
// ----------------------------------------------------------------------------
//  Description:
//  The combinational subunits operate on the supplied operands. The opcode
//  selects the result and any auxiliary outputs. Unselected operations return zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic         i_has_imm,
    input  logic [31: 0] i_displacement,
    input  logic         i_agu_base,
    input  logic         i_agu_index,
    input  logic [1: 0]  i_sib_scale,
    input  logic [3: 0]  i_tttn,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    input  logic [1: 0]  i_mem_size,
    output exu_result_t  o_result
);

    exu_result_t r_mov_result;
    exu_data_mov u_mov (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_mov_result)
    );
    exu_result_t r_movsx_result;
    exu_data_movsx u_movsx (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_movsx_result)
    );
    exu_result_t r_movzx_result;
    exu_data_movzx u_movzx (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_movzx_result)
    );
    exu_result_t r_lea_result;
    exu_data_lea u_lea (
        .i_src1_data    (i_src1_data),
        .i_src2_data    (i_src2_data),
        .i_displacement (i_displacement),
        .i_agu_base     (i_agu_base),
        .i_agu_index    (i_agu_index),
        .i_sib_scale    (i_sib_scale),
        .o_result       (r_lea_result)
    );
    exu_result_t r_xchg_result;
    exu_data_xchg u_xchg (
        .i_src1_data (i_src1_data),
        .o_result    (r_xchg_result)
    );
    exu_result_t r_cmpxchg_result;
    exu_data_cmpxchg u_cmpxchg (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_cmpxchg_result)
    );
    exu_result_t r_xadd_result;
    exu_data_xadd u_xadd (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_xadd_result)
    );
    exu_result_t r_setcc_result;
    exu_data_setcc u_setcc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (r_setcc_result)
    );
    exu_result_t r_cmov_result;
    exu_data_cmov u_cmov (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (r_cmov_result)
    );
    exu_result_t r_movbe_result;
    exu_data_movbe u_movbe (
        .i_src1_data (i_src1_data),
        .i_mem_size  (i_mem_size),
        .o_result    (r_movbe_result)
    );

    always_comb begin
        o_result = '0;
        case (i_opcode)
            `UOP_MOV    : o_result = r_mov_result;
            `UOP_MOVSX  : o_result = r_movsx_result;
            `UOP_MOVZX  : o_result = r_movzx_result;
            `UOP_LEA    : o_result = r_lea_result;
            `UOP_XCHG   : o_result = r_xchg_result;
            `UOP_CMPXCHG: o_result = r_cmpxchg_result;
            `UOP_XADD   : o_result = r_xadd_result;
            `UOP_SETCC  : o_result = r_setcc_result;
            `UOP_CMOV   : o_result = r_cmov_result;
            `UOP_MOVBE  : o_result = r_movbe_result;
            default     : ;
        endcase
    end
endmodule
