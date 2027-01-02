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
//  File       : exu_alu_mul_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_alu_mul test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_alu_mul test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_alu_mul_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    exu_result_t o_result;
    logic [31: 0] o_result_high;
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

    exu_alu_mul u_dut (
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .o_result      (o_result),
        .o_result_high (o_result_high)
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
            #1;
            wide = '0;
            calc = '0;
                begin
                    logic [63: 0] product;
                    product = 64'(a) * 64'(b);
                    if (o_result.result !== product[31: 0] || o_result_high !== product[63: 32] ||
                        o_result.cf !== (|product[63: 32]) || o_result.of !== (|product[63: 32]))
                        $fatal(1, "multiply mismatch at %0d", i);
                end
        end
        $display("PASS exu_alu_mul_tb");
        $finish;
    end

endmodule
