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
//  File       : exu_alu_idiv_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_alu_idiv test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_alu_idiv test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_alu_idiv_tb;
    logic [31: 0] i_src1_data;
    logic [63: 0] i_dividend;
    logic [ 1: 0] i_mem_size;
    exu_result_t o_result;
    logic [31: 0] o_result_high;
    logic o_divide_error;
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
    logic signed [63: 0] dividend_s, divisor_s, quotient, remainder;
    logic fits;

    exu_alu_idiv u_dut (
        .i_src1_data    (i_src1_data),
        .i_dividend     (i_dividend),
        .i_mem_size     (i_mem_size),
        .o_result       (o_result),
        .o_result_high  (o_result_high),
        .o_divide_error (o_divide_error)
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
            i_dividend = {{32{b[31]}}, b};
            i_mem_size = size;
            #1;
            begin
                case (size)
                    2'd0: begin dividend_s = 64'($signed(i_dividend[15: 0])); divisor_s = 64'($signed(a[7: 0])); end
                    2'd1: begin dividend_s = 64'($signed(i_dividend[31: 0])); divisor_s = 64'($signed(a[15: 0])); end
                    default: begin dividend_s = $signed(i_dividend); divisor_s = 64'($signed(a)); end
                endcase
                quotient = divisor_s != 0 ? dividend_s / divisor_s : 0;
                remainder = divisor_s != 0 ? dividend_s % divisor_s : 0;
                fits = size == 2'd0 ? (quotient >= -128 && quotient <= 127)     :
                       size == 2'd1 ? (quotient >= -32768 && quotient <= 32767) :
                                      (quotient >= -64'sd2147483648 && quotient <= 64'sd2147483647);
                if (o_divide_error !== (divisor_s == 0 || !fits)) $fatal(1, "divide error mismatch at %0d", i);
                if (divisor_s != 0 && fits) begin
                    calc = size == 2'd0 ? {16'd0, remainder[7: 0], quotient[7: 0]} : quotient[31: 0];
                    if (o_result.result !== calc || o_result_high !== remainder[31: 0])
                        $fatal(1, "divide result mismatch at %0d", i);
                end
            end
        end
        $display("PASS exu_alu_idiv_tb");
        $finish;
    end

endmodule
