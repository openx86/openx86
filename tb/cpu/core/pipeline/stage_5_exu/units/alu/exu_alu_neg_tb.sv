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
//  File       : exu_alu_neg_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_alu_neg test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_alu_neg test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_alu_neg_tb;
    logic [31: 0] i_src1_data;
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

    exu_alu_neg u_dut (
        .i_src1_data (i_src1_data),
        .o_result    (o_result)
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
            #1;
            rhs = a;
            calc = 32'd0 - rhs - 32'(1'b0);
            wide = {1'b0, 32'd0} - {1'b0, rhs} - 33'(1'b0);
            if (o_result.result !== (calc)) $fatal(1, "result mismatch at %0d", i);
            if (o_result.pf !== (~^calc[7: 0])) $fatal(1, "pf mismatch at %0d", i);
            if (o_result.zf !== (calc == 32'd0)) $fatal(1, "zf mismatch at %0d", i);
            if (o_result.sf !== (calc[31])) $fatal(1, "sf mismatch at %0d", i);
            if (o_result.cf !== (wide[32])) $fatal(1, "cf mismatch at %0d", i);
            if (o_result.of !== (a == 32'h8000_0000)) $fatal(1, "of mismatch at %0d", i);
            if (o_result.af !== (|a[3: 0])) $fatal(1, "af mismatch at %0d", i);
        end
        $display("PASS exu_alu_neg_tb");
        $finish;
    end

endmodule
