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
//  File        : isa_test_simd_gate_vector7_protected_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SIMD_GATE vector7_protected tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SIMD_GATE vector7_protected: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_simd_gate_vector7_protected_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 5];
    string labels [0: 5];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x338], ax
        // mov word ptr [0x33a], 8
        // mov word ptr [0x33c], 0x8e00
        // mov word ptr [0x33e], 0
        // mov dword ptr [0x280], 0x300003f
        // mov word ptr [0x284], 0
        // lidt [0x280]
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f022406100ff3c0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c76602801e010f0000028406c70300003f028006c7660000033e06c78e00033c06c70008033a06c70338a3008305580000e800000800bc660002009a;
        labels[0] = "ts_mode1";
        vectors[1] = 2722'h2ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff123456780000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000400a10000020005110ff3e0220f000002000de0200fc0220ff3e083c0200f0000022405100ff3c0220f08c883c0200f0000bb660000022005100ff3123456780000040005c7400000000000022405c73fc000000000022005c7000002801d010f00000000028405c7660300003f0000028005c700000000033e05c7668e000000033c05c76600080000033a05c76600000338a366009f056658660000e86600000800bc000200b3;
        labels[1] = "ts_mode2";
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x338], ax
        // mov word ptr [0x33a], 8
        // mov word ptr [0x33c], 0x8e00
        // mov word ptr [0x33e], 0
        // mov dword ptr [0x280], 0x300003f
        // mov word ptr [0x284], 0
        // lidt [0x280]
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[2] = 2722'h1ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb050045836667e589660eeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f0224066f0fc0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c76602801e010f0000028406c70300003f028006c7660000033e06c78e00033c06c70008033a06c70338a3008205580000e800000800bc6600020099;
        labels[2] = "mmx_ts_mode1";
        vectors[3] = 2722'h2ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6607004583e5890beb00000400a10000020005110ff3e0220f000002000de0200fc0220ff3e083c0200f00000224056f0fc0220f08c883c0200f0000bb660000022005100ff3123456780000040005c7400000000000022405c73fc000000000022005c7000002801d010f00000000028405c7660300003f0000028005c700000000033e05c7668e000000033c05c76600080000033a05c76600000338a366009e056658660000e86600000800bc000200b2;
        labels[3] = "mmx_ts_mode2";
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x338], ax
        // mov word ptr [0x33a], 8
        // mov word ptr [0x33c], 0x8e00
        // mov word ptr [0x33e], 0
        // mov dword ptr [0x280], 0x300003f
        // mov word ptr [0x284], 0
        // lidt [0x280]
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[4] = 2722'h1ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff1234567800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb050045836667e589660eeb0400a166020006110ff3e0220f000002000d66e0200fc0220ff3e08366c0200f040006ae0fc0220f08c88366c0200f0000bb022006100ff312345678040006c76640000000022406c7663fc00000022006c76602801e010f0000028406c70300003f028006c7660000033e06c78e00033c06c70008033a06c70338a3008205580000e800000800bc6600020099;
        labels[4] = "fx_ts_mode1";
        vectors[5] = 2722'h2ffffffff3fc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff12345678000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6607004583e5890beb00000400a10000020005110ff3e0220f000002000de0200fc0220ff3e083c0200f0000040005ae0fc0220f08c883c0200f0000bb660000022005100ff3123456780000040005c7400000000000022405c73fc000000000022005c7000002801d010f00000000028405c7660300003f0000028005c700000000033e05c7668e000000033c05c76600080000033a05c76600000338a366009e056658660000e86600000800bc000200b2;
        labels[5] = "fx_ts_mode2";
        for (int i = 0; i < 6; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_simd_gate_vector7_protected_tb PASS");
        $finish;
    end
endmodule
