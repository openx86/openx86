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
//  File        : isa_test_fxrstor_state_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end FXRSTOR state tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for FXRSTOR state: runs encoded instruction
//  vectors through cpu_core and checks GPR, EFLAGS and memory results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_fxrstor_state_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 2];
    string labels [0: 2];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // fninit
        // fld1
        // mov dword ptr [0x220], 0x3fc00000
        // movss xmm0, dword ptr [0x220]
        // mov dword ptr [0x224], 0x3f80
        // ldmxcsr [0x224]
        // fxsave [0x300]
        // fninit
        // pxor xmm0, xmm0
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // fxrstor [0x300]
        // fstp dword ptr [0x200]
        // movss dword ptr [0x204], xmm0
        // mov eax, dword ptr [0x204]
        // stmxcsr [0x208]
        // mov edx, dword ptr [0x208]
        vectors[0] = 2722'hffffffff3f80000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff00003f8000000000000000000000000000000000ffffffff3fc00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000208168b6602081eae0f0204a166020406110ff302001ed903000eae0f022416ae0f00001f80022406c766c0ef0f66e3db030006ae0f022416ae0f00003f80022406c766022006100ff33fc00000022006c766e8d9e3db00020057;
        labels[0] = "roundtrip_mode0";
        vectors[1] = 2722'h1ffffffff3f80000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff00003f8000000000000000000000000000000000ffffffff3fc00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000208168b6602081eae0f0204a166020406110ff302001ed903000eae0f022416ae0f00001f80022406c766c0ef0f66e3db030006ae0f022416ae0f00003f80022406c766022006100ff33fc00000022006c766e8d9e3db00020057;
        labels[1] = "roundtrip_mode1";
        vectors[2] = 2722'h2ffffffff3f80000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff00003f8000000000000000000000000000000000ffffffff3fc000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000208158b000002081dae0f00000204a10000020405110ff3000002001dd9000003000dae0f0000022415ae0f00001f800000022405c7c0ef0f66e3db0000030005ae0f0000022415ae0f00003f800000022405c70000022005100ff33fc000000000022005c7e8d9e3db0002006c;
        labels[2] = "roundtrip_mode2";
        for (int i = 0; i < 3; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_fxrstor_state_tb PASS");
        $finish;
    end
endmodule
