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
//  File       : exu_stack_push.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PUSH execution unit computing the stack-pointer decrement and stack write
//  data for push operations.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_has_imm and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = new_esp; o_result.cf =
//  1'b0; o_result.pf = 1'b0; o_result.af = 1'b0; o_result.zf = 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_stack_push (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_immediate, // Immediate
    input  logic                i_has_imm, // Has immediate
    input  logic        [1: 0]  i_mem_size, // Memory size
    output exu_result_t         o_result // Computed result
);

    logic [31: 0] src_data;
    logic [31: 0] stack_delta;

    assign stack_delta = exu_stack_slot_bytes(i_mem_size);
    assign src_data = exu_select_src2(i_has_imm, i_immediate, i_src1_data);
    // 16-bit stack (mem_size=01): SP wraps within 64 KB
    wire logic [31: 0] new_esp = (i_mem_size == 2'b01) ?
                     {16'h0, 16'(i_src2_data - stack_delta)} : (i_src2_data - stack_delta);

    assign o_result.result           = new_esp;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b1;
    assign o_result.mem_write_enable = 1'b1;
    assign o_result.mem_address      = new_esp;
    assign o_result.mem_write_data   = src_data;

endmodule
