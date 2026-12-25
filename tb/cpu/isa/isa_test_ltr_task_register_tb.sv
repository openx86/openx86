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
//  File        : isa_test_ltr_task_register_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end LTR task_register tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for LTR task_register: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_ltr_task_register_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 1];
    string labels [0: 1];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov dword ptr [0x318], 0x05000067
        // mov dword ptr [0x31c], 0x00008900
        // mov dword ptr [0x220], 0x0300001f
        // mov word ptr [0x224], 0
        // lgdt [0x220]
        // mov ax, 0x18
        // ltr ax
        // str bx
        vectors[0] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff0000001800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cb000fd8000f0018b8022016010f0000022406c70300001f022006c76600008900031c06c76605000067031806c7660000002f;
        labels[0] = "roundtrip_mode1";
        vectors[1] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff00000018000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cb000f66d8000f0018b8660000022015010f00000000022405c7660300001f0000022005c7000089000000031c05c7050000670000031805c700000039;
        labels[1] = "roundtrip_mode2";
        for (int i = 0; i < 2; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_ltr_task_register_tb PASS");
        $finish;
    end
endmodule
