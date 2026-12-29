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
//  File       : isa_test_bound_register_real_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  End-to-end ISA regression for BOUND register_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end BOUND register_real tests
// ============================================================================

`timescale 1ns/1ns
module isa_test_bound_register_real_tb;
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
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, 42
        // mov bx, 0
        // stc
        // faulting: .byte 0x62, 0xc0
        // after_bound: jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_bound-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'h1000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff0000002a00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb02004683e5890aebc062f90000bb0000002ab866001aa3c88c0018a3001a05580000e80800bc0000002a;
        labels[0] = "invalid_register_mode0";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_bound_register_real_tb PASS");
        $finish;
    end
endmodule
