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
//  File        : isa_test_call_far_protected_1_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end CALL far_protected_1 tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for CALL far_protected_1: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_call_far_protected_1_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 0];
    string labels [0: 0];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov esp, 0x800
        // callw here
        // here: pop ax
        // add ax, target-here
        // mov word ptr [0x220], ax
        // mov word ptr [0x222], 0
        // mov ax, cs
        // mov word ptr [0x224], ax
        // data32 lcall [0x220]
        // mov bx, 0x5678
        // jmp done
        // target: mov ax, 0x1234
        // data32 retf
        // done:
        vectors[0] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000800000000000000000000000000000000000000ffff000056780000ffff0000123400000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cb661234b805eb5678bb02201eff660224a3c88c0000022206c70220a3001c05580000e800000800bc660000002a;
        labels[0] = "return_mode1";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_call_far_protected_1_tb PASS");
        $finish;
    end
endmodule
