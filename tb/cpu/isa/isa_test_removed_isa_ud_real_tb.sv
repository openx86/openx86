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
//  File       : isa_test_removed_isa_ud_real_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 21:27:56 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for REMOVED_ISA ud_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end REMOVED_ISA ud_real tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_removed_isa_ud_real_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 14];
    string labels [0: 14];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: movss xmm0, xmm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b866c1100ff30000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[0] = "encoding_0_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: addps xmm0, xmm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866c1580f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[1] = "encoding_1_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: pavgb mm0, mm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866c1e00f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[2] = "encoding_2_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: movdqa xmm0, xmm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[3] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b866c16f0f660000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[3] = "encoding_3_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: movdqu xmm0, xmm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[4] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b866c16f0ff30000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[4] = "encoding_4_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: paddb xmm0, xmm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[5] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b866c1fc0f660000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[5] = "encoding_5_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: paddq mm0, mm1
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[6] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866c1d40f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[6] = "encoding_6_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: ldmxcsr [0x220]
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[7] = 2722'hffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb12345678b866022016ae0f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003205580000e80800bc00000042;
        labels[7] = "encoding_7_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: stmxcsr [0x220]
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[8] = 2722'hffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb12345678b86602201eae0f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003205580000e80800bc00000042;
        labels[8] = "encoding_8_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: sfence
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[9] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866f8ae0f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[9] = "encoding_9_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: prefetchnta byte ptr [0x220]
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[10] = 2722'hffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb12345678b866022006180f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003205580000e80800bc00000042;
        labels[10] = "encoding_10_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: fisttp dword ptr [0x220]
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[11] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b86602200edb0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[11] = "encoding_11_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: .byte 0x0f, 0xae, 0xc0
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[12] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866c0ae0f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[12] = "encoding_12_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: .byte 0x0f, 0xae, 0xc8
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[13] = 2722'hffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb03004683e5890aeb12345678b866c8ae0f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003005580000e80800bc00000040;
        labels[13] = "encoding_13_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x600
        // mov cr4, eax
        // mov bx, 0
        // faulting: .byte 0x0f, 0x71, 0x30, 0x01
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[14] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb04004683e5890aeb12345678b8660130710f0000bbe0220f000006000d66e0200fc0220ff3e08366c0200f001aa3c88c0018a3003105580000e80800bc00000041;
        labels[14] = "encoding_14_mode0";
        for (int i = 0; i < 15; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_removed_isa_ud_real_tb PASS");
        $finish;
    end
endmodule
