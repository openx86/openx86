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
//  File        : isa_test_simd_gate_vector6_protected_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SIMD_GATE vector6_protected tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SIMD_GATE vector6_protected: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_simd_gate_vector6_protected_tb;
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
        // mov word ptr [0x330], ax
        // mov word ptr [0x332], 8
        // mov word ptr [0x334], 0x8e00
        // mov word ptr [0x336], 0
        // mov dword ptr [0x280], 0x3000037
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov dword ptr [0x220], 0x3fc00000
        // mov dword ptr [0x224], 0x40000000
        // mov dword ptr [0x400], 0x12345678
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // mov eax, cr4
        // and eax, 0xfffffdff
        // mov cr4, eax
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f022406100ff3e0220ffffffdff2566e0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c76602801e010f0000028406c703000037028006c7660000033606c78e00033406c70008033206c70330a3008505580000e800000800bc660002009c;
        labels[0] = "osfxsr_mode1";
        vectors[1] = 2722'h2ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000400a10000020005110ff3e0220f000002000de0200fc0220ff3e083c0200f0000022405100ff3e0220ffffffdff25e0200f0000bb660000022005100ff3123456780000040005c7400000000000022405c73fc000000000022005c7000002801d010f00000000028405c766030000370000028005c700000000033605c7668e000000033405c76600080000033205c76600000330a36600a1056658660000e86600000800bc000200b5;
        labels[1] = "osfxsr_mode2";
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x330], ax
        // mov word ptr [0x332], 8
        // mov word ptr [0x334], 0x8e00
        // mov word ptr [0x336], 0
        // mov dword ptr [0x280], 0x3000037
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov dword ptr [0x220], 0x3fc00000
        // mov dword ptr [0x224], 0x40000000
        // mov dword ptr [0x400], 0x12345678
        // movss xmm0, dword ptr [0x220]
        // mov bx, 0
        // mov eax, cr0
        // or eax, 4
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[2] = 2722'h1ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f022406100ff3c0220f04c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c76602801e010f0000028406c703000037028006c7660000033606c78e00033406c70008033206c70330a3008305580000e800000800bc660002009a;
        labels[2] = "em_mode1";
        vectors[3] = 2722'h2ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000400a10000020005110ff3e0220f000002000de0200fc0220ff3e083c0200f0000022405100ff3c0220f04c883c0200f0000bb660000022005100ff3123456780000040005c7400000000000022405c73fc000000000022005c7000002801d010f00000000028405c766030000370000028005c700000000033605c7668e000000033405c76600080000033205c76600000330a366009f056658660000e86600000800bc000200b3;
        labels[3] = "em_mode2";
        for (int i = 0; i < 4; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_simd_gate_vector6_protected_tb PASS");
        $finish;
    end
endmodule
