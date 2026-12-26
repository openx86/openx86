// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : isa_test_system_fault_gp_real_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SYSTEM_FAULT gp_real tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SYSTEM_FAULT gp_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_system_fault_gp_real_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 2];
    string labels [0: 2];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov bx, 0
        // xor eax, eax
        // xor edx, edx
        // mov ecx, 0xdeadbeef
        // faulting: rdmsr
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb02004683e5890aeb12345678b866320fdeadbeefb966d23166c031660000bb0036a3c88c0034a3002505580000e80800bc00000035;
        labels[0] = "access_0_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov bx, 0
        // xor eax, eax
        // xor edx, edx
        // mov ecx, 0xfe
        // faulting: wrmsr
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb02004683e5890aeb12345678b866300f000000feb966d23166c031660000bb0036a3c88c0034a3002505580000e80800bc00000035;
        labels[1] = "access_1_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov bx, 0
        // xor eax, eax
        // xor edx, edx
        // mov ecx, 2
        // faulting: rdpmc
        // after_op: mov eax, 0x12345678
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'hffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb02004683e5890aeb12345678b866330f00000002b966d23166c031660000bb0036a3c88c0034a3002505580000e80800bc00000035;
        labels[2] = "access_2_mode0";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_system_fault_gp_real_tb PASS");
        $finish;
    end
endmodule
