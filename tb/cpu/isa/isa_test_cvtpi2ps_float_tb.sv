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
//  File        : isa_test_cvtpi2ps_float_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end CVTPI2PS float tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for CVTPI2PS float: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_cvtpi2ps_float_tb;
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
        // mov dword ptr [0x240], 1073741824
        // mov dword ptr [0x244], 1077936128
        // mov dword ptr [0x248], 1082130432
        // mov dword ptr [0x24c], 1084227584
        // movups xmm0, xmmword ptr [0x220]
        // movups xmm1, xmmword ptr [0x240]
        // mov dword ptr [0x280], 7
        // mov dword ptr [0x284], 9
        // movq mm1, qword ptr [0x280]
        // cvtpi2ps xmm0, mm1
        // movups xmmword ptr [0x200], xmm0
        // mov eax, dword ptr [0x200]
        // mov ebx, dword ptr [0x204]
        // mov ecx, dword ptr [0x208]
        // mov edx, dword ptr [0x20c]
        // emms
        vectors[0] = 2722'hffffffff41c80000ffffffff41800000ffffffff41100000ffffffff40e000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000770f020c168b6602080e8b6602041e8b660200a166020006110fc12a0f02800e6f0f00000009028406c76600000007028006c76602400e100f022006100f40a00000024c06c76640800000024806c76640400000024406c76640000000024006c76641c80000022c06c76641800000022806c76641100000022406c76640800000022006c76600020086;
        labels[0] = "convert_mode0";
        vectors[1] = 2722'h1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff41c80000ffffffff41800000ffffffff41100000ffffffff40e000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000770f020c168b6602080e8b6602041e8b660200a166020006110fc12a0f02800e6f0f00000009028406c76600000007028006c76602400e100f022006100f40a00000024c06c76640800000024806c76640400000024406c76640000000024006c76641c80000022c06c76641800000022806c76641100000022406c76640800000022006c76600020086;
        labels[1] = "convert_mode1";
        vectors[2] = 2722'h2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff41c80000ffffffff41800000ffffffff41100000ffffffff40e0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000770f0000020c158b000002080d8b000002041d8b00000200a10000020005110fc12a0f000002800d6f0f000000090000028405c7000000070000028005c7000002400d100f0000022005100f40a000000000024c05c7408000000000024805c7404000000000024405c7400000000000024005c741c800000000022c05c7418000000000022805c7411000000000022405c7408000000000022005c70002009c;
        labels[2] = "convert_mode2";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_cvtpi2ps_float_tb PASS");
        $finish;
    end
endmodule
