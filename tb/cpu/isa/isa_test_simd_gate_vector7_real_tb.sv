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
//  File        : isa_test_simd_gate_vector7_real_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SIMD_GATE vector7_real tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SIMD_GATE vector7_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_simd_gate_vector7_real_tb;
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
        // mov word ptr [0x1c], ax
        // mov ax, cs
        // mov word ptr [0x1e], ax
        // mov dword ptr [0x220], 0x3fc00000
        // mov dword ptr [0x224], 0x40000000
        // mov dword ptr [0x400], 0x12345678
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // mov eax, cr0
        // or eax, 8
        // mov cr0, eax
        // faulting: movss xmm0, dword ptr [0x224]
        // after_op: mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x200
        // mov cr4, eax
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x400]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb06004683e5890aeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f022406100ff3c0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c766001ea3c88c001ca3006205580000e80800bc00020072;
        labels[0] = "ts_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x1c], ax
        // mov ax, cs
        // mov word ptr [0x1e], ax
        // mov dword ptr [0x220], 0x3fc00000
        // mov dword ptr [0x224], 0x40000000
        // mov dword ptr [0x400], 0x12345678
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // mov eax, cr0
        // or eax, 8
        // mov cr0, eax
        // faulting: movq mm0, qword ptr [0x224]
        // after_op: mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x200
        // mov cr4, eax
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x400]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'hffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f0224066f0fc0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c766001ea3c88c001ca3006105580000e80800bc00020071;
        labels[1] = "mmx_ts_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x1c], ax
        // mov ax, cs
        // mov word ptr [0x1e], ax
        // mov dword ptr [0x220], 0x3fc00000
        // mov dword ptr [0x224], 0x40000000
        // mov dword ptr [0x400], 0x12345678
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // mov eax, cr0
        // or eax, 8
        // mov cr0, eax
        // faulting: fxsave [0x400]
        // after_op: mov eax, cr0
        // and eax, 0xfffffff3
        // mov cr0, eax
        // mov eax, cr4
        // or eax, 0x200
        // mov cr4, eax
        // movss dword ptr [0x200], xmm0
        // mov eax, dword ptr [0x400]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'hffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f040006ae0fc0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c766001ea3c88c001ca3006105580000e80800bc00020071;
        labels[2] = "fx_ts_mode0";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_simd_gate_vector7_real_tb PASS");
        $finish;
    end
endmodule
