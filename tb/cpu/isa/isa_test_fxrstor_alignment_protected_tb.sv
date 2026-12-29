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
//  File       : isa_test_fxrstor_alignment_protected_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for FXRSTOR alignment_protected: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end FXRSTOR alignment_protected tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_fxrstor_alignment_protected_tb;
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
        // mov word ptr [0x368], ax
        // mov word ptr [0x36a], 8
        // mov word ptr [0x36c], 0x8e00
        // mov word ptr [0x36e], 0
        // mov dword ptr [0x280], 0x0300006f
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov bx, 0
        // faulting: fxrstor [0x501]
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp+4], after_op-faulting
        // add esp, 4
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb04c48366050445836667e5896612eb12345678b86605010eae0f0000bb02801e010f0000028406c70300006f028006c7660000036e06c78e00036c06c70008036a06c70368a3003d05580000e800000800bc6600000058;
        labels[0] = "fault_mode1";
        vectors[1] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6604c48307044583e5890eeb12345678b8000005010dae0f0000bb66000002801d010f00000000028405c7660300006f0000028005c700000000036e05c7668e000000036c05c76600080000036a05c76600000368a3660053056658660000e86600000800bc0000006a;
        labels[1] = "fault_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_fxrstor_alignment_protected_tb PASS");
        $finish;
    end
endmodule
