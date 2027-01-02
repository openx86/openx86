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
//  File       : exu_stack_call_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_stack_call test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_stack_call test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_stack_call_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic [31: 0] i_displacement;
    logic i_has_imm;
    logic i_has_disp;
    logic [ 1: 0] i_mem_size;
    exu_result_t o_result;
    logic [31: 0] a;
    logic [31: 0] b;
    logic [31: 0] imm;
    logic [31: 0] calc;
    logic [31: 0] rhs;
    logic [32: 0] wide;
    logic [4: 0] flags;
    logic [4: 0] count;
    logic [1: 0] size;
    logic sel;

    exu_stack_call u_dut (
        .i_src1_data    (i_src1_data),
        .i_src2_data    (i_src2_data),
        .i_immediate    (i_immediate),
        .i_displacement (i_displacement),
        .i_has_imm      (i_has_imm),
        .i_has_disp     (i_has_disp),
        .i_mem_size     (i_mem_size),
        .o_result       (o_result)
    );

    initial begin
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            rhs = sel ? imm : b;
            i_src1_data = a;
            i_src2_data = b;
            i_immediate = imm;
            i_displacement = imm;
            i_has_imm = sel;
            i_has_disp = '0;
            i_mem_size = size;
            #1;
            calc = b - (size == 2'd1 ? 32'd2 : 32'd4);
            if (o_result.result !== (calc)) $fatal(1, "result mismatch at %0d", i);
            if (o_result.mem_valid !== (1'b1)) $fatal(1, "mem_valid mismatch at %0d", i);
            if (o_result.mem_write_enable !== (1'b1)) $fatal(1, "mem_write_enable mismatch at %0d", i);
            if (o_result.mem_address !== (calc)) $fatal(1, "mem_address mismatch at %0d", i);
            if (o_result.mem_write_data !== (sel ? imm : a)) $fatal(1, "mem_write_data mismatch at %0d", i);
        end
        $display("PASS exu_stack_call_tb");
        $finish;
    end

endmodule
