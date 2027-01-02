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
//  File       : exu_bit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute bit operations and select the result for the decoded opcode.
// ----------------------------------------------------------------------------
//  Description:
//  The combinational subunits operate on the supplied operands. The opcode
//  selects the result and any auxiliary outputs. Unselected operations return zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_bit (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic         i_has_imm,
    input  logic [1: 0]  i_mem_size,
    output exu_result_t  o_result
);

    wire logic [31: 0] bit_index = (i_has_imm ? i_immediate : i_src2_data) &
                                   ((i_mem_size == 2'b01) ? 32'h0000_000f : 32'h0000_001f);
    exu_result_t r_bt_result;
    exu_bit_bt u_bt (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (r_bt_result)
    );
    exu_result_t r_bts_result;
    exu_bit_bts u_bts (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (r_bts_result)
    );
    exu_result_t r_btr_result;
    exu_bit_btr u_btr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (r_btr_result)
    );
    exu_result_t r_btc_result;
    exu_bit_btc u_btc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (r_btc_result)
    );
    exu_result_t r_bsf_result;
    exu_bit_bsf u_bsf (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_bsf_result)
    );
    exu_result_t r_bsr_result;
    exu_bit_bsr u_bsr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_bsr_result)
    );

    always_comb begin
        o_result = '0;
        case (i_opcode)
            `UOP_BT : o_result = r_bt_result;
            `UOP_BTS: o_result = r_bts_result;
            `UOP_BTR: o_result = r_btr_result;
            `UOP_BTC: o_result = r_btc_result;
            `UOP_BSF: o_result = r_bsf_result;
            `UOP_BSR: o_result = r_bsr_result;
            default : ;
        endcase
    end
endmodule
