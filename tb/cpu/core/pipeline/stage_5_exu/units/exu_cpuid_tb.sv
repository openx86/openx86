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
//  File       : exu_cpuid_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:35:26 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_cpuid test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_cpuid test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_cpuid_tb;
    logic [31: 0] i_eax_in;
    logic [31: 0] i_ecx_in;
    logic [31: 0] o_eax;
    logic [31: 0] o_ebx;
    logic [31: 0] o_ecx;
    logic [31: 0] o_edx;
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

    exu_cpuid u_dut (
        .i_eax_in (i_eax_in),
        .i_ecx_in (i_ecx_in),
        .o_eax    (o_eax),
        .o_ebx    (o_ebx),
        .o_ecx    (o_ecx),
        .o_edx    (o_edx)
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
            i_eax_in = '0;
            i_ecx_in = '0;
            #1;
                i_ecx_in = b;
                case (i % 3)
                    0: i_eax_in = 32'd0;
                    1: i_eax_in = 32'd1;
                    default: i_eax_in = a | 32'h8000_0000;
                endcase
                #1;
                case (i % 3)
                    0: if (o_ebx !== 32'h6e65_704f || o_edx !== 32'h2d36_3858 || o_ecx !== 32'h6565_7246)
                           $fatal(1, "CPUID vendor mismatch at %0d", i);
                    1: if (o_eax == 0 || o_edx == 0 || o_ebx != 0 || o_ecx != 0)
                           $fatal(1, "CPUID feature leaf mismatch at %0d", i);
                    default: if ({o_eax, o_ebx, o_ecx, o_edx} !== 128'd0)
                                 $fatal(1, "CPUID unsupported leaf mismatch at %0d", i);
                endcase
        end
        $display("PASS exu_cpuid_tb");
        $finish;
    end

endmodule
