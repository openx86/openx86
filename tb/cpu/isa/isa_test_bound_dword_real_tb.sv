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
//  File       : isa_test_bound_dword_real_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for BOUND dword_real: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end BOUND dword_real tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_bound_dword_real_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 6];
    string labels [0: 6];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 4294967291
        // mov dword ptr [0x224], 5
        // mov eax, 4294967290
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234fffffffffffffffa00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bbfffffffab86600000005022406c766fffffffb022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[0] = "lower_-5_upper_5_value_-6_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 4294967291
        // mov dword ptr [0x224], 5
        // mov eax, 4294967291
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000000fffffffffffffffb00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bbfffffffbb86600000005022406c766fffffffb022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[1] = "lower_-5_upper_5_value_-5_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 4294967291
        // mov dword ptr [0x224], 5
        // mov eax, 0
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000000ffffffff0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bb00000000b86600000005022406c766fffffffb022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[2] = "lower_-5_upper_5_value_0_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 4294967291
        // mov dword ptr [0x224], 5
        // mov eax, 5
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[3] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000000ffffffff0000000500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bb00000005b86600000005022406c766fffffffb022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[3] = "lower_-5_upper_5_value_5_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 4294967291
        // mov dword ptr [0x224], 5
        // mov eax, 6
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[4] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff0000000600000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bb00000006b86600000005022406c766fffffffb022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[4] = "lower_-5_upper_5_value_6_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 5
        // mov dword ptr [0x224], 4294967291
        // mov eax, 0
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[5] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bb00000000b866fffffffb022406c76600000005022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[5] = "lower_5_upper_-5_value_0_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x14], ax
        // mov ax, cs
        // mov word ptr [0x16], ax
        // mov dword ptr [0x220], 2147483648
        // mov dword ptr [0x224], 2147483647
        // mov eax, 4294967295
        // mov bx, 0
        // stc
        // faulting: bound eax, qword ptr [0x220]
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[6] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000000ffffffffffffffff00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0220066266f90000bbffffffffb8667fffffff022406c76680000000022006c7660016a3c88c0014a3002f05580000e80800bc0000003f;
        labels[6] = "lower_-2147483648_upper_2147483647_value_-1_mode0";
        for (int i = 0; i < 7; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_bound_dword_real_tb PASS");
        $finish;
    end
endmodule
