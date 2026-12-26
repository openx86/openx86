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
//  File        : isa_test_fxrstor_reserved_real_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end FXRSTOR reserved_real tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for FXRSTOR reserved_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_fxrstor_reserved_real_tb;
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
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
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
        // handler: mov bp, sp
        // add word ptr [bp], after_op-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffff000012340000ffff0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb380025e0df05000eae0f0000bbe3db00010000051806c766050006ae0fe8d9e3db0036a3c88c0034a3002f05580000e80800bc0000003f;
        labels[0] = "fault_mode0";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_fxrstor_reserved_real_tb PASS");
        $finish;
    end
endmodule
