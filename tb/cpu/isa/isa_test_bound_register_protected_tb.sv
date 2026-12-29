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
//  File       : isa_test_bound_register_protected_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for BOUND register_protected: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end BOUND register_protected tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_bound_register_protected_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 1];
    string labels [0: 1];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x330], ax
        // mov word ptr [0x332], 8
        // mov word ptr [0x334], 0x8e00
        // mov word ptr [0x336], 0
        // mov dword ptr [0x280], 0x03000037
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov eax, 42
        // mov bx, 0
        // stc
        // faulting: .byte 0x62, 0xc0
        // after_bound: jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_bound-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1000000000000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff0000002a000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb020045836667e589660eebc062f90000bb0000002ab86602801e010f0000028406c703000037028006c7660000033606c78e00033406c70008033206c70330a3003b05580000e800000800bc6600000052;
        labels[0] = "invalid_register_mode1";
        vectors[1] = 2722'h2000000000000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff0000002a00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6602004583e5890bebc062f90000bb660000002ab8000002801d010f00000000028405c766030000370000028005c700000000033605c7668e000000033405c76600080000033205c76600000330a366004f056658660000e86600000800bc00000063;
        labels[1] = "invalid_register_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_bound_register_protected_tb PASS");
        $finish;
    end
endmodule
