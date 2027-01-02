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
//  File       : exu_shift.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute shift operations and select the result for the decoded opcode.
// ----------------------------------------------------------------------------
//  Description:
//  The combinational subunits operate on the supplied operands. The opcode
//  selects the result and any auxiliary outputs. Unselected operations return zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic         i_has_imm,
    input  logic [1: 0]  i_mem_size,
    input  logic         i_cf,
    input  logic [31: 0] i_ecx,
    output exu_result_t  o_result
);

    exu_result_t r_shl_result;
    exu_shift_shl u_shl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_shl_result)
    );
    exu_result_t r_shr_result;
    exu_shift_shr u_shr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_shr_result)
    );
    exu_result_t r_sar_result;
    exu_shift_sar u_sar (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_sar_result)
    );
    exu_result_t r_rol_result;
    exu_shift_rol u_rol (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_rol_result)
    );
    exu_result_t r_ror_result;
    exu_shift_ror u_ror (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_ror_result)
    );
    exu_result_t r_rcl_result;
    exu_shift_rcl u_rcl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (i_mem_size),
        .o_result    (r_rcl_result)
    );
    exu_result_t r_rcr_result;
    exu_shift_rcr u_rcr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (i_mem_size),
        .o_result    (r_rcr_result)
    );
    exu_result_t r_shld_result;
    exu_shift_shld u_shld (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_ecx       (i_ecx),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_shld_result)
    );
    exu_result_t r_shrd_result;
    exu_shift_shrd u_shrd (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_ecx       (i_ecx),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_shrd_result)
    );

    always_comb begin
        o_result = '0;
        case (i_opcode)
            `UOP_SHL : o_result = r_shl_result;
            `UOP_SHR : o_result = r_shr_result;
            `UOP_SAR : o_result = r_sar_result;
            `UOP_ROL : o_result = r_rol_result;
            `UOP_ROR : o_result = r_ror_result;
            `UOP_RCL : o_result = r_rcl_result;
            `UOP_RCR : o_result = r_rcr_result;
            `UOP_SHLD: o_result = r_shld_result;
            `UOP_SHRD: o_result = r_shrd_result;
            default  : ;
        endcase
    end
endmodule
