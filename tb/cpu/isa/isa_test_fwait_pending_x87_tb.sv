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
//  File       : isa_test_fwait_pending_x87_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for FWAIT pending_x87: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end FWAIT pending_x87 tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_fwait_pending_x87_tb;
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
        // mov word ptr [0x380], ax
        // mov word ptr [0x382], 8
        // mov word ptr [0x384], 0x8e00
        // mov word ptr [0x386], 0
        // mov dword ptr [0x280], 0x03000087
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov eax, cr0
        // or eax, 0x20
        // mov cr0, eax
        // fninit
        // mov word ptr [0x220], 0x037b
        // fldcw word ptr [0x220]
        // fld1
        // fldz
        // fdivp st(1), st(0)
        // fnstsw ax
        // mov word ptr [0x200], ax
        // mov bx, 0
        // faulting: fwait
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // fnclex
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1000080840000808400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bbe2db010045836667e5896610eb12345678b8669b0000bb0200a3e0dff9deeed9e8d902202ed9037b022006c7e3dbc0220f20c88366c0200f02801e010f0000028406c703000087028006c7660000038606c78e00038406c70008038206c70380a3005a05580000e800000800bc6600000073;
        labels[0] = "deferred_mode1";
        vectors[1] = 2722'h2000080840000808400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb66e2db01004583e5890deb12345678b89b0000bb6600000200a366e0dff9deeed9e8d9000002202dd9037b0000022005c766e3dbc0220f20c883c0200f000002801d010f00000000028405c766030000870000028005c700000000038605c7668e000000038405c76600080000038205c76600000380a3660075056658660000e86600000800bc0000008b;
        labels[1] = "deferred_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_fwait_pending_x87_tb PASS");
        $finish;
    end
endmodule
