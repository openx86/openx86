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
//  File       : isa_test_iret_protected_mode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:51 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for IRET protected_mode: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end IRET protected_mode tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_iret_protected_mode_tb;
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
        // mov word ptr [0x400], ax
        // mov word ptr [0x402], 8
        // mov word ptr [0x404], 0x8e00
        // mov word ptr [0x406], 0
        // mov dword ptr [0x280], 0x03000107
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // int 0x20
        // jmp done
        // handler: mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000800000000000000000000000000000000000000ffff00001234000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb05eb20cd02801e010f0000028406c703000107028006c7660000040606c78e00040406c70008040206c70400a3003105580000e800000800bc660000003f;
        labels[0] = "return_mode1";
        vectors[1] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000800000000000000000000000000000000000000ffff0000123400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6605eb20cd000002801d010f00000000028405c766030001070000028005c700000000040605c7668e000000040405c76600080000040205c76600000400a3660045056658660000e86600000800bc00000053;
        labels[1] = "return_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_iret_protected_mode_tb PASS");
        $finish;
    end
endmodule
