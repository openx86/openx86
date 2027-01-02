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
//  File       : exu_stack.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute stack operations and select the result for the decoded opcode.
// ----------------------------------------------------------------------------
//  Description:
//  The combinational subunits operate on the supplied operands. The opcode
//  selects the result and any auxiliary outputs. Unselected operations return zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_stack (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic [31: 0] i_displacement,
    input  logic         i_has_imm,
    input  logic         i_has_disp,
    input  logic [1: 0]  i_mem_size,
    output exu_result_t  o_result
);

    exu_result_t r_call_result;
    exu_stack_call u_call (
        .i_src1_data    (i_src1_data),
        .i_src2_data    (i_src2_data),
        .i_immediate    (i_immediate),
        .i_displacement (i_displacement),
        .i_has_imm      (i_has_imm),
        .i_has_disp     (i_has_disp),
        .i_mem_size     (i_mem_size),
        .o_result       (r_call_result)
    );
    exu_result_t r_ret_result;
    exu_stack_ret u_ret (
        .i_src1_data (i_src1_data),
        .o_result    (r_ret_result)
    );
    exu_result_t r_push_result;
    exu_stack_push u_push (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_push_result)
    );
    exu_result_t r_pop_result;
    exu_stack_pop u_pop (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_pop_result)
    );

    always_comb begin
        o_result = '0;
        case (i_opcode)
            `UOP_CALL: o_result = r_call_result;
            `UOP_RET : o_result = r_ret_result;
            `UOP_PUSH: o_result = r_push_result;
            `UOP_POP : o_result = r_pop_result;
            default  : ;
        endcase
    end
endmodule
