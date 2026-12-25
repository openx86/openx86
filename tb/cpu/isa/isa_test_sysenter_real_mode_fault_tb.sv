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
//  File        : isa_test_sysenter_real_mode_fault_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end SYSENTER real_mode_fault tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for SYSENTER real_mode_fault: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_sysenter_real_mode_fault_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 0];
    string labels [0: 0];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // callw here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov ax, 0x1234
        // sysenter
        // mov bx, 0xdead
        // jmp done
        // handler: mov bx, ax
        // done:
        vectors[0] = 2722'hffff00001234000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000c38902ebdeadbb340f1234b80036a3c88c0034a3001605580000e80800bc0000001e;
        labels[0] = "general_protection_mode0";
        for (int i = 0; i < 1; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_sysenter_real_mode_fault_tb PASS");
        $finish;
    end
endmodule
