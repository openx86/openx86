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
//  File       : isa_test_hlt_interrupt_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:51 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for HLT interrupt: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end HLT interrupt tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_hlt_interrupt_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 0];
    string labels [0: 0];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x80], ax
        // mov ax, cs
        // mov word ptr [0x82], ax
        // sti
        // hlt
        // jmp done
        // handler: mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'h3000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000800000000000000000000000000000000000000ffff0000123400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04ebf4fb0082a3c88c0080a3001005580000e80800bc0000001a;
        labels[0] = "resume_mode3";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_hlt_interrupt_tb PASS");
        $finish;
    end
endmodule
