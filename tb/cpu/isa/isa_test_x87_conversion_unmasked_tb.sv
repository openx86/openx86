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
//  File       : isa_test_x87_conversion_unmasked_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for X87_CONVERSION unmasked: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end X87_CONVERSION unmasked tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_x87_conversion_unmasked_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 3];
    string labels [0: 3];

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
        // mov dword ptr [0x200], 0xaaaaaaaa
        // mov word ptr [0x220], 0x035f
        // fldcw word ptr [0x220]
        // mov dword ptr [0x224], 0x3fc00000
        // fld dword ptr [0x224]
        // fistp dword ptr [0x200]
        // fnstsw ax
        // mov word ptr [0x204], ax
        // mov bx, 0
        // faulting: fwait
        // after_op: mov eax, 0x12345678
        // movzx edx, word ptr [0x204]
        // jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // fnclex
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1ffffffff00000002000000000000000000000000000000000000000000000000000000000000000000000000000000000000babf000082a000000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bbe2db010045836667e5896610eb020416b70f6612345678b8669b0000bb0204a3e0df02001edb022406d93fc00000022406c76602202ed9035f022006c7aaaaaaaa020006c766e3dbc0220f20c88366c0200f02801e010f0000028406c703000087028006c7660000038606c78e00038406c70008038206c70380a3007405580000e800000800bc660000008d;
        labels[0] = "precision_mode1";
        vectors[1] = 2722'h2ffffffff00000002000000000000000000000000000000000000000000000000000000000000000000000000000000000000babf000082a000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb66e2db01004583e5890deb0000020415b70f12345678b89b0000bb6600000204a366e0df000002001ddb0000022405d93fc000000000022405c7000002202dd9035f0000022005c766aaaaaaaa0000020005c7e3dbc0220f20c883c0200f000002801d010f00000000028405c766030000870000028005c700000000038605c7668e000000038405c76600080000038205c76600000380a3660096056658660000e86600000800bc000000ac;
        labels[1] = "precision_mode2";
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
        // mov dword ptr [0x200], 0xaaaaaaaa
        // mov word ptr [0x220], 0x0377
        // fldcw word ptr [0x220]
        // mov dword ptr [0x240], 0
        // mov dword ptr [0x244], 0x80000000
        // mov word ptr [0x248], 0x407f
        // fld tbyte ptr [0x240]
        // fstp dword ptr [0x200]
        // fnstsw ax
        // mov word ptr [0x204], ax
        // mov bx, 0
        // faulting: fwait
        // after_op: mov eax, 0x12345678
        // movzx edx, word ptr [0x204]
        // jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // fnclex
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[2] = 2722'h1ffffffffaaaaaaaa000000000000000000000000000000000000000000000000000000000000000000000000000000000000babf0000b88800000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bbe2db010045836667e5896610eb020416b70f6612345678b8669b0000bb0204a3e0df02001ed902402edb407f024806c780000000024406c76600000000024006c76602202ed90377022006c7aaaaaaaa020006c766e3dbc0220f20c88366c0200f02801e010f0000028406c703000087028006c7660000038606c78e00038406c70008038206c70380a3008305580000e800000800bc660000009c;
        labels[2] = "overflow_mode1";
        vectors[3] = 2722'h2ffffffffaaaaaaaa000000000000000000000000000000000000000000000000000000000000000000000000000000000000babf0000b88800000000000000000000ffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb66e2db01004583e5890deb0000020415b70f12345678b89b0000bb6600000204a366e0df000002001dd9000002402ddb407f0000024805c766800000000000024405c7000000000000024005c7000002202dd903770000022005c766aaaaaaaa0000020005c7e3dbc0220f20c883c0200f000002801d010f00000000028405c766030000870000028005c700000000038605c7668e000000038405c76600080000038205c76600000380a36600a9056658660000e86600000800bc000000bf;
        labels[3] = "overflow_mode2";
        for (int i = 0; i < 4; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_x87_conversion_unmasked_tb PASS");
        $finish;
    end
endmodule
