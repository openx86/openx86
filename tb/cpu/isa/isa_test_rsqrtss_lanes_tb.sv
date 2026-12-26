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
//  File        : isa_test_rsqrtss_lanes_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end RSQRTSS lanes tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for RSQRTSS lanes: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_rsqrtss_lanes_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 2];
    string labels [0: 2];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov dword ptr [0x220], 1082130432
        // mov dword ptr [0x224], 1091567616
        // mov dword ptr [0x228], 1098907648
        // mov dword ptr [0x22c], 1103626240
        // mov dword ptr [0x240], 1065353216
        // mov dword ptr [0x244], 1082130432
        // mov dword ptr [0x248], 1098907648
        // mov dword ptr [0x24c], 1115684864
        // movups xmm0, xmmword ptr [0x220]
        // movups xmm1, xmmword ptr [0x240]
        // rsqrtss xmm0, xmm1
        // movups xmmword ptr [0x200], xmm0
        // mov eax, dword ptr [0x200]
        // mov ebx, dword ptr [0x204]
        // mov ecx, dword ptr [0x208]
        // mov edx, dword ptr [0x20c]
        vectors[0] = 2722'hffffffff41c80000ffffffff41800000ffffffff41100000ffffffff3f8000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000020c168b6602080e8b6602041e8b660200a166020006110fc1520ff302400e100f022006100f42800000024c06c76641800000024806c76640800000024406c7663f800000024006c76641c80000022c06c76641800000022806c76641100000022406c76640800000022006c7660002006e;
        labels[0] = "scalar_mode0";
        vectors[1] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff41c80000ffffffff41800000ffffffff41100000ffffffff3f8000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000020c168b6602080e8b6602041e8b660200a166020006110fc1520ff302400e100f022006100f42800000024c06c76641800000024806c76640800000024406c7663f800000024006c76641c80000022c06c76641800000022806c76641100000022406c76640800000022006c7660002006e;
        labels[1] = "scalar_mode1";
        vectors[2] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff41c80000ffffffff41800000ffffffff41100000ffffffff3f80000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000020c158b000002080d8b000002041d8b00000200a10000020005110fc1520ff3000002400d100f0000022005100f428000000000024c05c7418000000000024805c7408000000000024405c73f8000000000024005c741c800000000022c05c7418000000000022805c7411000000000022405c7408000000000022005c700020080;
        labels[2] = "scalar_mode2";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_rsqrtss_lanes_tb PASS");
        $finish;
    end
endmodule
