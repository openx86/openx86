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
//  File        : isa_test_sse_exception_vector6_real_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SSE_EXCEPTION vector6_real tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SSE_EXCEPTION vector6_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_sse_exception_vector6_real_tb;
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
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr4
        // and eax, 0xfffffbff
        // or eax, 0x200
        // mov cr4, eax
        // mov dword ptr [0x220], 0x3f800000
        // mov dword ptr [0x224], 0x0
        // mov dword ptr [0x228], 0x1d80
        // ldmxcsr [0x228]
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // stc
        // faulting: divss xmm0, dword ptr [0x224]
        // after_op: stmxcsr [0x204]
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x204]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001d8400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb06004683e5890aeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00001d80022806c76600000000022406c7663f800000022006c766e0220f000002000d66fffffbff2566e0200f001aa3c88c0018a3005f05580000e80800bc0002006f;
        labels[0] = "zero_divide_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr4
        // and eax, 0xfffffbff
        // or eax, 0x200
        // mov cr4, eax
        // mov dword ptr [0x220], 0x0
        // mov dword ptr [0x224], 0x0
        // mov dword ptr [0x228], 0x1f00
        // ldmxcsr [0x228]
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // stc
        // faulting: divss xmm0, dword ptr [0x224]
        // after_op: stmxcsr [0x204]
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x204]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'hffffffff0000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001f0100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb06004683e5890aeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00001f00022806c76600000000022406c76600000000022006c766e0220f000002000d66fffffbff2566e0200f001aa3c88c0018a3005f05580000e80800bc0002006f;
        labels[1] = "invalid_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x18], ax
        // mov ax, cs
        // mov word ptr [0x1a], ax
        // mov eax, cr4
        // and eax, 0xfffffbff
        // or eax, 0x200
        // mov cr4, eax
        // mov dword ptr [0x220], 0x3f800000
        // mov dword ptr [0x224], 0x40400000
        // mov dword ptr [0x228], 0xf80
        // ldmxcsr [0x228]
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // stc
        // faulting: divss xmm0, dword ptr [0x224]
        // after_op: stmxcsr [0x204]
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x204]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'hffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00000fa000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb06004683e5890aeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00000f80022806c76640400000022406c7663f800000022006c766e0220f000002000d66fffffbff2566e0200f001aa3c88c0018a3005f05580000e80800bc0002006f;
        labels[2] = "precision_mode0";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_sse_exception_vector6_real_tb PASS");
        $finish;
    end
endmodule
