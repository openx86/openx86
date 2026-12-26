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
//  File        : isa_test_sse_exception_vector19_protected_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SSE_EXCEPTION vector19_protected tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SSE_EXCEPTION vector19_protected: runs
//  encoded instruction vectors through cpu_core and checks GPR, EFLAGS and
//  memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_sse_exception_vector19_protected_tb;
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
        // mov word ptr [0x398], ax
        // mov word ptr [0x39a], 8
        // mov word ptr [0x39c], 0x8e00
        // mov word ptr [0x39e], 0
        // mov dword ptr [0x280], 0x300009f
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov eax, cr4
        // or eax, 0x600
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1ffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001d84000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00001d80022806c76600000000022406c7663f800000022006c766e0220f000006000d66e0200f02801e010f0000028406c70300009f028006c7660000039e06c78e00039c06c70008039a06c70398a3007a05580000e800000800bc6600020091;
        labels[0] = "zero_divide_mode1";
        vectors[1] = 2722'h2ffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001d840000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000204a10000020005110ff3000002041dae0f00000224055e0ff3f90000bb660000022005100ff30000022815ae0f00001d800000022805c7000000000000022405c73f8000000000022005c7e0220f000006000de0200f000002801d010f00000000028405c7660300009f0000028005c700000000039e05c7668e000000039c05c76600080000039a05c76600000398a366009c056658660000e86600000800bc000200b0;
        labels[1] = "zero_divide_mode2";
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x398], ax
        // mov word ptr [0x39a], 8
        // mov word ptr [0x39c], 0x8e00
        // mov word ptr [0x39e], 0
        // mov dword ptr [0x280], 0x300009f
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov eax, cr4
        // or eax, 0x600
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[2] = 2722'h1ffffffff0000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001f01000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00001f00022806c76600000000022406c76600000000022006c766e0220f000006000d66e0200f02801e010f0000028406c70300009f028006c7660000039e06c78e00039c06c70008039a06c70398a3007a05580000e800000800bc6600020091;
        labels[2] = "invalid_mode1";
        vectors[3] = 2722'h2ffffffff0000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00001f010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000204a10000020005110ff3000002041dae0f00000224055e0ff3f90000bb660000022005100ff30000022815ae0f00001f000000022805c7000000000000022405c7000000000000022005c7e0220f000006000de0200f000002801d010f00000000028405c7660300009f0000028005c700000000039e05c7668e000000039c05c76600080000039a05c76600000398a366009c056658660000e86600000800bc000200b0;
        labels[3] = "invalid_mode2";
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x398], ax
        // mov word ptr [0x39a], 8
        // mov word ptr [0x39c], 0x8e00
        // mov word ptr [0x39e], 0
        // mov dword ptr [0x280], 0x300009f
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // mov eax, cr4
        // or eax, 0x600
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
        // handler: mov ebp, esp
        // add dword ptr [ebp], after_op-faulting
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[4] = 2722'h1ffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00000fa0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb060045836667e589660eeb0204a166020006110ff302041eae0f0224065e0ff3f90000bb022006100ff3022816ae0f00000f80022806c76640400000022406c7663f800000022006c766e0220f000006000d66e0200f02801e010f0000028406c70300009f028006c7660000039e06c78e00039c06c70008039a06c70398a3007a05580000e800000800bc6600020091;
        labels[4] = "precision_mode1";
        vectors[5] = 2722'h2ffffffff3f80000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00001234ffffffff00000fa00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6608004583e5890beb00000204a10000020005110ff3000002041dae0f00000224055e0ff3f90000bb660000022005100ff30000022815ae0f00000f800000022805c7404000000000022405c73f8000000000022005c7e0220f000006000de0200f000002801d010f00000000028405c7660300009f0000028005c700000000039e05c7668e000000039c05c76600080000039a05c76600000398a366009c056658660000e86600000800bc000200b0;
        labels[5] = "precision_mode2";
        for (int i = 0; i < 6; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_sse_exception_vector19_protected_tb PASS");
        $finish;
    end
endmodule
