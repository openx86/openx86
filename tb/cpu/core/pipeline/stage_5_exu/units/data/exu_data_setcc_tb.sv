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
//  File       : exu_data_setcc_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_data_setcc test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_data_setcc test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_data_setcc_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic i_has_imm;
    logic [ 3: 0] i_tttn;
    logic i_cf;
    logic i_pf;
    logic i_zf;
    logic i_sf;
    logic i_of;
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

    exu_data_setcc u_dut (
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
        .o_result    (o_result)
    );

    initial begin
        for (int i = 0; i < 512; i++) begin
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
            i_has_imm = sel;
            i_tttn = 4'(i);
            i_cf = flags[0];
            i_pf = flags[1];
            i_zf = flags[3];
            i_sf = flags[2];
            i_of = flags[4];
            #1;
            if (o_result.result !== (exu_tb_condition(4'(i), flags) ? 32'd1 : 32'd0)) $fatal(1, "result mismatch at %0d", i);
        end
        $display("PASS exu_data_setcc_tb");
        $finish;
    end

endmodule
