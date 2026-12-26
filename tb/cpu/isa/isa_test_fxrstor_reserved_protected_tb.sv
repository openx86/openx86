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
//  File        : isa_test_fxrstor_reserved_protected_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end FXRSTOR reserved_protected tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for FXRSTOR reserved_protected: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_fxrstor_reserved_protected_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 1];
    string labels [0: 1];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x368], ax
        // mov word ptr [0x36a], 8
        // mov word ptr [0x36c], 0x8e00
        // mov word ptr [0x36e], 0
        // mov dword ptr [0x280], 0x0300006f
        // mov word ptr [0x284], 0
        // lidt [0x280]
        // fninit
        // fld1
        // fxsave [0x500]
        // mov dword ptr [0x518], 0x10000
        // fninit
        // mov bx, 0
        // faulting: fxrstor [0x500]
        // after_op: fnstsw ax
        // and ax, 0x3800
        // jmp done
        // handler: mov ebp, esp
        // add dword ptr [ebp+4], after_op-faulting
        // add esp, 4
        // mov bx, 0x1234
        // iretd
        // done:
        vectors[0] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000012340000ffff000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf661234bb04c48366050445836667e5896612eb380025e0df05000eae0f0000bbe3db00010000051806c766050006ae0fe8d9e3db02801e010f0000028406c70300006f028006c7660000036e06c78e00036c06c70008036a06c70368a3005005580000e800000800bc660000006b;
        labels[0] = "fault_mode1";
        vectors[1] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000012340000ffff00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb6604c48307044583e5890eeb38002566e0df000005000dae0f0000bb66e3db000100000000051805c70000050005ae0fe8d9e3db000002801d010f00000000028405c7660300006f0000028005c700000000036e05c7668e000000036c05c76600080000036a05c76600000368a366006b056658660000e86600000800bc00000082;
        labels[1] = "fault_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_fxrstor_reserved_protected_tb PASS");
        $finish;
    end
endmodule
