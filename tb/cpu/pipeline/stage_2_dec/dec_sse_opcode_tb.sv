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
//  File        : dec_sse_opcode_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_sse_opcode
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_sse_opcode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of SSE opcode decode: MOV family and arithmetic instructions
//    - Verify decode of ADD/SUB/MUL packed and scalar instructions
//  Test Flow:
//    1. Apply SSE instruction byte vectors one at a time
//    2. Compare hit flags for MOVAPS/MOVSS/ADDPS/ADDSS and others
//    3. Summarize decode results for all vectors
//  Key Checkpoints:
//    - Each vector hits the expected SSE opcode
//    - The o_opcode_sse_any summary signal is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_sse_opcode_tb;

    logic i_prefix_f2;
    logic i_prefix_f3;
    logic i_prefix_66;
    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_sse_MOVAPS;
    logic o_opcode_sse_MOVUPS;
    logic o_opcode_sse_MOVSS;
    logic o_opcode_sse_MOVLPS;
    logic o_opcode_sse_MOVHPS;
    logic o_opcode_sse_MOVHLPS;
    logic o_opcode_sse_MOVLHPS;
    logic o_opcode_sse_MOVNTPS;
    logic o_opcode_sse_MOVMSKPS;
    logic o_opcode_sse_ADDPS;
    logic o_opcode_sse_ADDSS;
    logic o_opcode_sse_SUBPS;
    logic o_opcode_sse_SUBSS;
    logic o_opcode_sse_MULPS;
    logic o_opcode_sse_MULSS;
    logic o_opcode_sse_DIVPS;
    logic o_opcode_sse_DIVSS;
    logic o_opcode_sse_SQRTPS;
    logic o_opcode_sse_SQRTSS;
    logic o_opcode_sse_RCPPS;
    logic o_opcode_sse_RCPSS;
    logic o_opcode_sse_RSQRTPS;
    logic o_opcode_sse_RSQRTSS;
    logic o_opcode_sse_MAXPS;
    logic o_opcode_sse_MAXSS;
    logic o_opcode_sse_MINPS;
    logic o_opcode_sse_MINSS;
    logic o_opcode_sse_CMPPS;
    logic o_opcode_sse_CMPSS;
    logic o_opcode_sse_COMISS;
    logic o_opcode_sse_UCOMISS;
    logic o_opcode_sse_ANDPS;
    logic o_opcode_sse_ANDNPS;
    logic o_opcode_sse_ORPS;
    logic o_opcode_sse_XORPS;
    logic o_opcode_sse_UNPCKLPS;
    logic o_opcode_sse_UNPCKHPS;
    logic o_opcode_sse_SHUFPS;
    logic o_opcode_sse_CVTPI2PS;
    logic o_opcode_sse_CVTSI2SS;
    logic o_opcode_sse_CVTTPS2PI;
    logic o_opcode_sse_CVTTSS2SI;
    logic o_opcode_sse_CVTPS2PI;
    logic o_opcode_sse_CVTSS2SI;
    logic o_opcode_sse_PAVGB;
    logic o_opcode_sse_PAVGW;
    logic o_opcode_sse_PEXTRW;
    logic o_opcode_sse_PINSRW;
    logic o_opcode_sse_PMINUB;
    logic o_opcode_sse_PMINSW;
    logic o_opcode_sse_PMAXUB;
    logic o_opcode_sse_PMAXSW;
    logic o_opcode_sse_PMOVMSKB;
    logic o_opcode_sse_PMULHUW;
    logic o_opcode_sse_PSADBW;
    logic o_opcode_sse_MASKMOVQ;
    logic o_opcode_sse_PSHUFW;
    logic o_opcode_sse_MOVNTQ;
    logic o_opcode_sse_SFENCE;
    logic o_opcode_sse_LDMXCSR;
    logic o_opcode_sse_STMXCSR;
    logic o_opcode_sse_PREFETCHNTA;
    logic o_opcode_sse_PREFETCHT0;
    logic o_opcode_sse_PREFETCHT1;
    logic o_opcode_sse_PREFETCHT2;
    logic o_opcode_sse_any;

    dec_sse_opcode u_dut (
        .o_opcode_sse_MOVAPS      (o_opcode_sse_MOVAPS),
        .o_opcode_sse_MOVUPS      (o_opcode_sse_MOVUPS),
        .o_opcode_sse_MOVSS       (o_opcode_sse_MOVSS),
        .o_opcode_sse_MOVLPS      (o_opcode_sse_MOVLPS),
        .o_opcode_sse_MOVHPS      (o_opcode_sse_MOVHPS),
        .o_opcode_sse_MOVHLPS     (o_opcode_sse_MOVHLPS),
        .o_opcode_sse_MOVLHPS     (o_opcode_sse_MOVLHPS),
        .o_opcode_sse_MOVNTPS     (o_opcode_sse_MOVNTPS),
        .o_opcode_sse_MOVMSKPS    (o_opcode_sse_MOVMSKPS),
        .o_opcode_sse_ADDPS       (o_opcode_sse_ADDPS),
        .o_opcode_sse_ADDSS       (o_opcode_sse_ADDSS),
        .o_opcode_sse_SUBPS       (o_opcode_sse_SUBPS),
        .o_opcode_sse_SUBSS       (o_opcode_sse_SUBSS),
        .o_opcode_sse_MULPS       (o_opcode_sse_MULPS),
        .o_opcode_sse_MULSS       (o_opcode_sse_MULSS),
        .o_opcode_sse_DIVPS       (o_opcode_sse_DIVPS),
        .o_opcode_sse_DIVSS       (o_opcode_sse_DIVSS),
        .o_opcode_sse_SQRTPS      (o_opcode_sse_SQRTPS),
        .o_opcode_sse_SQRTSS      (o_opcode_sse_SQRTSS),
        .o_opcode_sse_RCPPS       (o_opcode_sse_RCPPS),
        .o_opcode_sse_RCPSS       (o_opcode_sse_RCPSS),
        .o_opcode_sse_RSQRTPS     (o_opcode_sse_RSQRTPS),
        .o_opcode_sse_RSQRTSS     (o_opcode_sse_RSQRTSS),
        .o_opcode_sse_MAXPS       (o_opcode_sse_MAXPS),
        .o_opcode_sse_MAXSS       (o_opcode_sse_MAXSS),
        .o_opcode_sse_MINPS       (o_opcode_sse_MINPS),
        .o_opcode_sse_MINSS       (o_opcode_sse_MINSS),
        .o_opcode_sse_CMPPS       (o_opcode_sse_CMPPS),
        .o_opcode_sse_CMPSS       (o_opcode_sse_CMPSS),
        .o_opcode_sse_COMISS      (o_opcode_sse_COMISS),
        .o_opcode_sse_UCOMISS     (o_opcode_sse_UCOMISS),
        .o_opcode_sse_ANDPS       (o_opcode_sse_ANDPS),
        .o_opcode_sse_ANDNPS      (o_opcode_sse_ANDNPS),
        .o_opcode_sse_ORPS        (o_opcode_sse_ORPS),
        .o_opcode_sse_XORPS       (o_opcode_sse_XORPS),
        .o_opcode_sse_UNPCKLPS    (o_opcode_sse_UNPCKLPS),
        .o_opcode_sse_UNPCKHPS    (o_opcode_sse_UNPCKHPS),
        .o_opcode_sse_SHUFPS      (o_opcode_sse_SHUFPS),
        .o_opcode_sse_CVTPI2PS    (o_opcode_sse_CVTPI2PS),
        .o_opcode_sse_CVTSI2SS    (o_opcode_sse_CVTSI2SS),
        .o_opcode_sse_CVTTPS2PI   (o_opcode_sse_CVTTPS2PI),
        .o_opcode_sse_CVTTSS2SI   (o_opcode_sse_CVTTSS2SI),
        .o_opcode_sse_CVTPS2PI    (o_opcode_sse_CVTPS2PI),
        .o_opcode_sse_CVTSS2SI    (o_opcode_sse_CVTSS2SI),
        .o_opcode_sse_PAVGB       (o_opcode_sse_PAVGB),
        .o_opcode_sse_PAVGW       (o_opcode_sse_PAVGW),
        .o_opcode_sse_PEXTRW      (o_opcode_sse_PEXTRW),
        .o_opcode_sse_PINSRW      (o_opcode_sse_PINSRW),
        .o_opcode_sse_PMINUB      (o_opcode_sse_PMINUB),
        .o_opcode_sse_PMINSW      (o_opcode_sse_PMINSW),
        .o_opcode_sse_PMAXUB      (o_opcode_sse_PMAXUB),
        .o_opcode_sse_PMAXSW      (o_opcode_sse_PMAXSW),
        .o_opcode_sse_PMOVMSKB    (o_opcode_sse_PMOVMSKB),
        .o_opcode_sse_PMULHUW     (o_opcode_sse_PMULHUW),
        .o_opcode_sse_PSADBW      (o_opcode_sse_PSADBW),
        .o_opcode_sse_MASKMOVQ    (o_opcode_sse_MASKMOVQ),
        .o_opcode_sse_PSHUFW      (o_opcode_sse_PSHUFW),
        .o_opcode_sse_MOVNTQ      (o_opcode_sse_MOVNTQ),
        .o_opcode_sse_SFENCE      (o_opcode_sse_SFENCE),
        .o_opcode_sse_LDMXCSR     (o_opcode_sse_LDMXCSR),
        .o_opcode_sse_STMXCSR     (o_opcode_sse_STMXCSR),
        .o_opcode_sse_PREFETCHNTA (o_opcode_sse_PREFETCHNTA),
        .o_opcode_sse_PREFETCHT0  (o_opcode_sse_PREFETCHT0),
        .o_opcode_sse_PREFETCHT1  (o_opcode_sse_PREFETCHT1),
        .o_opcode_sse_PREFETCHT2  (o_opcode_sse_PREFETCHT2),
        .o_opcode_sse_any         (o_opcode_sse_any),
        .i_prefix_f2              (i_prefix_f2),
        .i_prefix_f3              (i_prefix_f3),
        .i_prefix_66              (i_prefix_66),
        .i_instruction            (i_instruction)
    );

    // Exhaustively apply SSE opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of SSE opcode decode: MOV family and arithmetic instructions
    //   - Verify decode of ADD/SUB/MUL packed and scalar instructions
    // Key checkpoints:
    //   - Each vector hits the expected SSE opcode
    //   - The o_opcode_sse_any summary signal is correct
    // Test sequence:
    //   - Drive i_instruction[0] from 8'h00.
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[0] from 8'h0F.
    //   - Drive i_instruction[1] from 8'h28.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h10.
    initial begin
        // Default neutral stimulus
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_sse_MOVAPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h28;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b1) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 1 (o_opcode_sse_MOVAPS)");
            $finish(1);
        end
        // Vector 2: o_opcode_sse_MOVUPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h10;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b1) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 2 (o_opcode_sse_MOVUPS)");
            $finish(1);
        end
        // Vector 3: o_opcode_sse_MOVSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h10;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b1) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 3 (o_opcode_sse_MOVSS)");
            $finish(1);
        end
        // Vector 4: o_opcode_sse_MOVLPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h12;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b1) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 4 (o_opcode_sse_MOVLPS)");
            $finish(1);
        end
        // Vector 5: o_opcode_sse_MOVHPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h16;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b1) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 5 (o_opcode_sse_MOVHPS)");
            $finish(1);
        end
        // Vector 6: o_opcode_sse_MOVHLPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h12;
        i_instruction[2] = 8'hC0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b1) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 6 (o_opcode_sse_MOVHLPS)");
            $finish(1);
        end
        // Vector 7: o_opcode_sse_MOVLHPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h16;
        i_instruction[2] = 8'hC0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b1) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 7 (o_opcode_sse_MOVLHPS)");
            $finish(1);
        end
        // Vector 8: o_opcode_sse_MOVNTPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2B;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b1) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 8 (o_opcode_sse_MOVNTPS)");
            $finish(1);
        end
        // Vector 9: o_opcode_sse_MOVMSKPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h50;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b1) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 9 (o_opcode_sse_MOVMSKPS)");
            $finish(1);
        end
        // Vector 10: o_opcode_sse_ADDPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h58;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b1) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 10 (o_opcode_sse_ADDPS)");
            $finish(1);
        end
        // Vector 11: o_opcode_sse_ADDSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h58;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b1) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 11 (o_opcode_sse_ADDSS)");
            $finish(1);
        end
        // Vector 12: o_opcode_sse_SUBPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5C;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b1) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 12 (o_opcode_sse_SUBPS)");
            $finish(1);
        end
        // Vector 13: o_opcode_sse_SUBSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5C;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b1) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 13 (o_opcode_sse_SUBSS)");
            $finish(1);
        end
        // Vector 14: o_opcode_sse_MULPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h59;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b1) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 14 (o_opcode_sse_MULPS)");
            $finish(1);
        end
        // Vector 15: o_opcode_sse_MULSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h59;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b1) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 15 (o_opcode_sse_MULSS)");
            $finish(1);
        end
        // Vector 16: o_opcode_sse_DIVPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5E;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b1) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 16 (o_opcode_sse_DIVPS)");
            $finish(1);
        end
        // Vector 17: o_opcode_sse_DIVSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5E;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b1) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 17 (o_opcode_sse_DIVSS)");
            $finish(1);
        end
        // Vector 18: o_opcode_sse_SQRTPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h51;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b1) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 18 (o_opcode_sse_SQRTPS)");
            $finish(1);
        end
        // Vector 19: o_opcode_sse_SQRTSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h51;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b1) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 19 (o_opcode_sse_SQRTSS)");
            $finish(1);
        end
        // Vector 20: o_opcode_sse_RCPPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h53;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b1) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 20 (o_opcode_sse_RCPPS)");
            $finish(1);
        end
        // Vector 21: o_opcode_sse_RCPSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h53;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b1) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 21 (o_opcode_sse_RCPSS)");
            $finish(1);
        end
        // Vector 22: o_opcode_sse_RSQRTPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h52;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b1) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 22 (o_opcode_sse_RSQRTPS)");
            $finish(1);
        end
        // Vector 23: o_opcode_sse_RSQRTSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h52;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b1) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 23 (o_opcode_sse_RSQRTSS)");
            $finish(1);
        end
        // Vector 24: o_opcode_sse_MAXPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5F;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b1) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 24 (o_opcode_sse_MAXPS)");
            $finish(1);
        end
        // Vector 25: o_opcode_sse_MAXSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5F;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b1) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 25 (o_opcode_sse_MAXSS)");
            $finish(1);
        end
        // Vector 26: o_opcode_sse_MINPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5D;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b1) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 26 (o_opcode_sse_MINPS)");
            $finish(1);
        end
        // Vector 27: o_opcode_sse_MINSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h5D;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b1) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 27 (o_opcode_sse_MINSS)");
            $finish(1);
        end
        // Vector 28: o_opcode_sse_CMPPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b1) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 28 (o_opcode_sse_CMPPS)");
            $finish(1);
        end
        // Vector 29: o_opcode_sse_CMPSS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b1) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 29 (o_opcode_sse_CMPSS)");
            $finish(1);
        end
        // Vector 30: o_opcode_sse_COMISS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2F;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b1) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 30 (o_opcode_sse_COMISS)");
            $finish(1);
        end
        // Vector 31: o_opcode_sse_UCOMISS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2E;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b1) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 31 (o_opcode_sse_UCOMISS)");
            $finish(1);
        end
        // Vector 32: o_opcode_sse_ANDPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h54;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b1) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 32 (o_opcode_sse_ANDPS)");
            $finish(1);
        end
        // Vector 33: o_opcode_sse_ANDNPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h55;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b1) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 33 (o_opcode_sse_ANDNPS)");
            $finish(1);
        end
        // Vector 34: o_opcode_sse_ORPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h56;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b1) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 34 (o_opcode_sse_ORPS)");
            $finish(1);
        end
        // Vector 35: o_opcode_sse_XORPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h57;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b1) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 35 (o_opcode_sse_XORPS)");
            $finish(1);
        end
        // Vector 36: o_opcode_sse_UNPCKLPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h14;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b1) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 36 (o_opcode_sse_UNPCKLPS)");
            $finish(1);
        end
        // Vector 37: o_opcode_sse_UNPCKHPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h15;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b1) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 37 (o_opcode_sse_UNPCKHPS)");
            $finish(1);
        end
        // Vector 38: o_opcode_sse_SHUFPS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC6;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b1) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 38 (o_opcode_sse_SHUFPS)");
            $finish(1);
        end
        // Vector 39: o_opcode_sse_CVTPI2PS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2A;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b1) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 39 (o_opcode_sse_CVTPI2PS)");
            $finish(1);
        end
        // Vector 40: o_opcode_sse_CVTSI2SS
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2A;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b1) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 40 (o_opcode_sse_CVTSI2SS)");
            $finish(1);
        end
        // Vector 41: o_opcode_sse_CVTTPS2PI
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2C;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b1) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 41 (o_opcode_sse_CVTTPS2PI)");
            $finish(1);
        end
        // Vector 42: o_opcode_sse_CVTTSS2SI
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2C;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b1) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 42 (o_opcode_sse_CVTTSS2SI)");
            $finish(1);
        end
        // Vector 43: o_opcode_sse_CVTPS2PI
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2D;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b1) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 43 (o_opcode_sse_CVTPS2PI)");
            $finish(1);
        end
        // Vector 44: o_opcode_sse_CVTSS2SI
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b1;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h2D;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b1) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 44 (o_opcode_sse_CVTSS2SI)");
            $finish(1);
        end
        // Vector 45: o_opcode_sse_PAVGB
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b1) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 45 (o_opcode_sse_PAVGB)");
            $finish(1);
        end
        // Vector 46: o_opcode_sse_PAVGW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b1) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 46 (o_opcode_sse_PAVGW)");
            $finish(1);
        end
        // Vector 47: o_opcode_sse_PEXTRW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b1) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 47 (o_opcode_sse_PEXTRW)");
            $finish(1);
        end
        // Vector 48: o_opcode_sse_PINSRW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC4;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b1) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 48 (o_opcode_sse_PINSRW)");
            $finish(1);
        end
        // Vector 49: o_opcode_sse_PMINUB
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDA;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b1) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 49 (o_opcode_sse_PMINUB)");
            $finish(1);
        end
        // Vector 50: o_opcode_sse_PMINSW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hEA;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b1) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 50 (o_opcode_sse_PMINSW)");
            $finish(1);
        end
        // Vector 51: o_opcode_sse_PMAXUB
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDE;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b1) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 51 (o_opcode_sse_PMAXUB)");
            $finish(1);
        end
        // Vector 52: o_opcode_sse_PMAXSW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hEE;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b1) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 52 (o_opcode_sse_PMAXSW)");
            $finish(1);
        end
        // Vector 53: o_opcode_sse_PMOVMSKB
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD7;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b1) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 53 (o_opcode_sse_PMOVMSKB)");
            $finish(1);
        end
        // Vector 54: o_opcode_sse_PMULHUW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE4;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b1) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 54 (o_opcode_sse_PMULHUW)");
            $finish(1);
        end
        // Vector 55: o_opcode_sse_PSADBW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF6;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b1) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 55 (o_opcode_sse_PSADBW)");
            $finish(1);
        end
        // Vector 56: o_opcode_sse_MASKMOVQ
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF7;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b1) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 56 (o_opcode_sse_MASKMOVQ)");
            $finish(1);
        end
        // Vector 57: o_opcode_sse_PSHUFW
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h70;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b1) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 57 (o_opcode_sse_PSHUFW)");
            $finish(1);
        end
        // Vector 58: o_opcode_sse_MOVNTQ
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE7;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b1) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 58 (o_opcode_sse_MOVNTQ)");
            $finish(1);
        end
        // Vector 59: o_opcode_sse_LDMXCSR
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAE;
        i_instruction[2] = 8'h10;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b1) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 59 (o_opcode_sse_LDMXCSR)");
            $finish(1);
        end
        // Vector 60: o_opcode_sse_STMXCSR
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAE;
        i_instruction[2] = 8'h18;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b1) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 60 (o_opcode_sse_STMXCSR)");
            $finish(1);
        end
        // Vector 61: o_opcode_sse_PREFETCHNTA
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b1) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 61 (o_opcode_sse_PREFETCHNTA)");
            $finish(1);
        end
        // Vector 62: o_opcode_sse_PREFETCHT0
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h08;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b1) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 62 (o_opcode_sse_PREFETCHT0)");
            $finish(1);
        end
        // Vector 63: o_opcode_sse_PREFETCHT1
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h10;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b1) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b0) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 63 (o_opcode_sse_PREFETCHT1)");
            $finish(1);
        end
        // Vector 64: o_opcode_sse_PREFETCHT2
        i_prefix_f2 = 1'b0;
        i_prefix_f3 = 1'b0;
        i_prefix_66 = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h18;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_sse_MOVAPS !== 1'b0) ||
            (o_opcode_sse_MOVUPS !== 1'b0) ||
            (o_opcode_sse_MOVSS !== 1'b0) ||
            (o_opcode_sse_MOVLPS !== 1'b0) ||
            (o_opcode_sse_MOVHPS !== 1'b0) ||
            (o_opcode_sse_MOVHLPS !== 1'b0) ||
            (o_opcode_sse_MOVLHPS !== 1'b0) ||
            (o_opcode_sse_MOVNTPS !== 1'b0) ||
            (o_opcode_sse_MOVMSKPS !== 1'b0) ||
            (o_opcode_sse_ADDPS !== 1'b0) ||
            (o_opcode_sse_ADDSS !== 1'b0) ||
            (o_opcode_sse_SUBPS !== 1'b0) ||
            (o_opcode_sse_SUBSS !== 1'b0) ||
            (o_opcode_sse_MULPS !== 1'b0) ||
            (o_opcode_sse_MULSS !== 1'b0) ||
            (o_opcode_sse_DIVPS !== 1'b0) ||
            (o_opcode_sse_DIVSS !== 1'b0) ||
            (o_opcode_sse_SQRTPS !== 1'b0) ||
            (o_opcode_sse_SQRTSS !== 1'b0) ||
            (o_opcode_sse_RCPPS !== 1'b0) ||
            (o_opcode_sse_RCPSS !== 1'b0) ||
            (o_opcode_sse_RSQRTPS !== 1'b0) ||
            (o_opcode_sse_RSQRTSS !== 1'b0) ||
            (o_opcode_sse_MAXPS !== 1'b0) ||
            (o_opcode_sse_MAXSS !== 1'b0) ||
            (o_opcode_sse_MINPS !== 1'b0) ||
            (o_opcode_sse_MINSS !== 1'b0) ||
            (o_opcode_sse_CMPPS !== 1'b0) ||
            (o_opcode_sse_CMPSS !== 1'b0) ||
            (o_opcode_sse_COMISS !== 1'b0) ||
            (o_opcode_sse_UCOMISS !== 1'b0) ||
            (o_opcode_sse_ANDPS !== 1'b0) ||
            (o_opcode_sse_ANDNPS !== 1'b0) ||
            (o_opcode_sse_ORPS !== 1'b0) ||
            (o_opcode_sse_XORPS !== 1'b0) ||
            (o_opcode_sse_UNPCKLPS !== 1'b0) ||
            (o_opcode_sse_UNPCKHPS !== 1'b0) ||
            (o_opcode_sse_SHUFPS !== 1'b0) ||
            (o_opcode_sse_CVTPI2PS !== 1'b0) ||
            (o_opcode_sse_CVTSI2SS !== 1'b0) ||
            (o_opcode_sse_CVTTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTTSS2SI !== 1'b0) ||
            (o_opcode_sse_CVTPS2PI !== 1'b0) ||
            (o_opcode_sse_CVTSS2SI !== 1'b0) ||
            (o_opcode_sse_PAVGB !== 1'b0) ||
            (o_opcode_sse_PAVGW !== 1'b0) ||
            (o_opcode_sse_PEXTRW !== 1'b0) ||
            (o_opcode_sse_PINSRW !== 1'b0) ||
            (o_opcode_sse_PMINUB !== 1'b0) ||
            (o_opcode_sse_PMINSW !== 1'b0) ||
            (o_opcode_sse_PMAXUB !== 1'b0) ||
            (o_opcode_sse_PMAXSW !== 1'b0) ||
            (o_opcode_sse_PMOVMSKB !== 1'b0) ||
            (o_opcode_sse_PMULHUW !== 1'b0) ||
            (o_opcode_sse_PSADBW !== 1'b0) ||
            (o_opcode_sse_MASKMOVQ !== 1'b0) ||
            (o_opcode_sse_PSHUFW !== 1'b0) ||
            (o_opcode_sse_MOVNTQ !== 1'b0) ||
            (o_opcode_sse_SFENCE !== 1'b0) ||
            (o_opcode_sse_LDMXCSR !== 1'b0) ||
            (o_opcode_sse_STMXCSR !== 1'b0) ||
            (o_opcode_sse_PREFETCHNTA !== 1'b0) ||
            (o_opcode_sse_PREFETCHT0 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT1 !== 1'b0) ||
            (o_opcode_sse_PREFETCHT2 !== 1'b1) ||
            (o_opcode_sse_any !== 1'b1)
        ) begin
            $display("FAIL dec_sse_opcode vector 64 (o_opcode_sse_PREFETCHT2)");
            $finish(1);
        end
        $display("PASS dec_sse_opcode_tb");
        $finish;
    end

endmodule
