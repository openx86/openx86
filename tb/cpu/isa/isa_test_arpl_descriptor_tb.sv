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
//  File       : isa_test_arpl_descriptor_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:51 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for ARPL descriptor: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end ARPL descriptor tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_arpl_descriptor_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 1];
    string labels [0: 1];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov ax, 0x10
        // mov bx, 0x13
        // arpl ax, bx
        vectors[0] = 2722'h10000000000000000000000400000004000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000000130000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000d8630013bb0010b800000008;
        labels[0] = "valid_mode1";
        vectors[1] = 2722'h20000000000000000000000400000004000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000013000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000d8630013bb660010b8660000000a;
        labels[1] = "valid_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_arpl_descriptor_tb PASS");
        $finish;
    end
endmodule
