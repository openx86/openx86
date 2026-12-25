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
//  File        : isa_test_call_far_indirect_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end CALL far_indirect tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for CALL far_indirect: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_call_far_indirect_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 0];
    string labels [0: 0];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // callw here
        // here: pop ax
        // add ax, target-here
        // mov word ptr [0x220], ax
        // mov ax, cs
        // mov word ptr [0x222], ax
        // mov bx, 0
        // lcallw [0x220]
        // mov bx, 0x5678
        // jmp done
        // target: mov ax, 0x1234
        // retfw
        // done:
        vectors[0] = 2722'hffff00000800000000000000000000000000000000000000ffff000056780000ffff00001234000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cb1234b804eb5678bb02201eff0000bb0222a3c88c0220a3001805580000e80800bc00000022;
        labels[0] = "return_mode0";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_call_far_indirect_tb PASS");
        $finish;
    end
endmodule
