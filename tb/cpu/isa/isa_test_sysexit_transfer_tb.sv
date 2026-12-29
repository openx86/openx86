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
//  File       : isa_test_sysexit_transfer_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:51 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for SYSEXIT transfer: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end SYSEXIT transfer tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_sysexit_transfer_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 1];
    string labels [0: 1];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov esp, 0x900
        // mov ecx, 0x174
        // mov eax, 8
        // xor edx, edx
        // wrmsr
        // mov ecx, 0x175
        // mov eax, 0x800
        // wrmsr
        // callw here
        // here: pop ax
        // add ax, entered-here
        // movzx eax, ax
        // mov ecx, 0x176
        // wrmsr
        // stc
        // sti
        // sysenter
        // mov bx, 0xdead
        // jmp done
        // entered: .code32
        // mov dword ptr [0x320], 0xffff
        // mov dword ptr [0x324], 0x00cff300
        // mov word ptr [0x318], 0x27
        // lgdt [0x318]
        // mov ax, 0x23
        // mov ds, ax
        // callw exit_here
        // exit_here: pop ax
        // add ax, returned-exit_here
        // movzx edx, ax
        // mov ecx, 0x900
        // sysexit
        // mov bx, 0xdead
        // returned: mov bx, cs
        // mov si, ss
        // mov eax, esp
        // done:
        vectors[0] = 2722'h10000000000000000000000000000000000000000000000000000ffff0000002300000000000000000000000000000000000000000000000000000000000000000000ffff0000001bffffffff00000900000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000e089d68c66cb8c66deadbb66350f00000900b9d0b70f0014056658660000e866d88e0023b8660000031815010f00270000031805c76600cff3000000032405c70000ffff0000032005c74aebdeadbb340ffbf9300f00000176b966c0b70f66001905580000e8300f00000800b86600000175b966300fd2316600000008b86600000174b96600000900bc660001008b;
        labels[0] = "selectors_mode1";
        vectors[1] = 2722'h20000000000000000000000000000000000000000000000000000ffff0000002300000000000000000000000000000000000000000000000000000000000000000000ffff0000001bffffffff0000090000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000e089d68c66cb8c66deadbb66350f00000900b9d0b70f0014056658660000e866d88e0023b8660000031815010f00270000031805c76600cff3000000032405c70000ffff0000032005c74aebdeadbb66340ffbf9300f00000176b9c0b70f001a056658660000e866300f00000800b800000175b9300fd23100000008b800000174b900000900bc00000087;
        labels[1] = "selectors_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_sysexit_transfer_tb PASS");
        $finish;
    end
endmodule
