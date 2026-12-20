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
//  File        : dec_sse_opcode.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SSE1 and Integer SSE opcode decode with mandatory-prefix awareness
// ----------------------------------------------------------------------------
//  Module Overview:
//  SSE1 and integer-SSE opcode decoder with mandatory-prefix awareness
//  producing one-hot opcode selects.
// ============================================================================

module dec_sse_opcode (
    output logic                o_opcode_sse_MOVAPS,
    output logic                o_opcode_sse_MOVUPS,
    output logic                o_opcode_sse_MOVSS,
    output logic                o_opcode_sse_MOVLPS,
    output logic                o_opcode_sse_MOVHPS,
    output logic                o_opcode_sse_MOVHLPS,
    output logic                o_opcode_sse_MOVLHPS,
    output logic                o_opcode_sse_MOVNTPS,
    output logic                o_opcode_sse_MOVMSKPS,
    output logic                o_opcode_sse_ADDPS,
    output logic                o_opcode_sse_ADDSS,
    output logic                o_opcode_sse_SUBPS,
    output logic                o_opcode_sse_SUBSS,
    output logic                o_opcode_sse_MULPS,
    output logic                o_opcode_sse_MULSS,
    output logic                o_opcode_sse_DIVPS,
    output logic                o_opcode_sse_DIVSS,
    output logic                o_opcode_sse_SQRTPS,
    output logic                o_opcode_sse_SQRTSS,
    output logic                o_opcode_sse_RCPPS,
    output logic                o_opcode_sse_RCPSS,
    output logic                o_opcode_sse_RSQRTPS,
    output logic                o_opcode_sse_RSQRTSS,
    output logic                o_opcode_sse_MAXPS,
    output logic                o_opcode_sse_MAXSS,
    output logic                o_opcode_sse_MINPS,
    output logic                o_opcode_sse_MINSS,
    output logic                o_opcode_sse_CMPPS,
    output logic                o_opcode_sse_CMPSS,
    output logic                o_opcode_sse_COMISS,
    output logic                o_opcode_sse_UCOMISS,
    output logic                o_opcode_sse_ANDPS,
    output logic                o_opcode_sse_ANDNPS,
    output logic                o_opcode_sse_ORPS,
    output logic                o_opcode_sse_XORPS,
    output logic                o_opcode_sse_UNPCKLPS,
    output logic                o_opcode_sse_UNPCKHPS,
    output logic                o_opcode_sse_SHUFPS,
    output logic                o_opcode_sse_CVTPI2PS,
    output logic                o_opcode_sse_CVTSI2SS,
    output logic                o_opcode_sse_CVTTPS2PI,
    output logic                o_opcode_sse_CVTTSS2SI,
    output logic                o_opcode_sse_CVTPS2PI,
    output logic                o_opcode_sse_CVTSS2SI,
    output logic                o_opcode_sse_PAVGB,
    output logic                o_opcode_sse_PAVGW,
    output logic                o_opcode_sse_PEXTRW,
    output logic                o_opcode_sse_PINSRW,
    output logic                o_opcode_sse_PMINUB,
    output logic                o_opcode_sse_PMINSW,
    output logic                o_opcode_sse_PMAXUB,
    output logic                o_opcode_sse_PMAXSW,
    output logic                o_opcode_sse_PMOVMSKB,
    output logic                o_opcode_sse_PMULHUW,
    output logic                o_opcode_sse_PSADBW,
    output logic                o_opcode_sse_MASKMOVQ,
    output logic                o_opcode_sse_PSHUFW,
    output logic                o_opcode_sse_MOVNTQ,
    output logic                o_opcode_sse_SFENCE,
    output logic                o_opcode_sse_LDMXCSR,
    output logic                o_opcode_sse_STMXCSR,
    output logic                o_opcode_sse_PREFETCHNTA,
    output logic                o_opcode_sse_PREFETCHT0,
    output logic                o_opcode_sse_PREFETCHT1,
    output logic                o_opcode_sse_PREFETCHT2,
    output logic                o_opcode_sse_any,
    input  logic                i_prefix_f2,
    input  logic                i_prefix_f3,
    input  logic                i_prefix_66,
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    logic         np;
    logic         esc_0f;
    logic [ 7: 0] op;
    logic [ 1: 0] modrm_mod;
    logic [ 2: 0] modrm_reg;
    logic [ 2: 0] modrm_rm;

    assign np        = ~i_prefix_f2 & ~i_prefix_f3 & ~i_prefix_66;
    assign esc_0f    = (i_instruction[0][7: 0] == 8'h0F);
    assign op        = i_instruction[1][7: 0];
    assign modrm_mod = i_instruction[2][7: 6];
    assign modrm_reg = i_instruction[2][5: 3];
    assign modrm_rm  = i_instruction[2][2: 0];
    logic         modrm_is_reg;
    logic         modrm_is_mem;
    logic         modrm_reg_is_010;
    logic         modrm_reg_is_011;
    assign modrm_is_reg     = (modrm_mod == 2'b11);
    assign modrm_is_mem     = (modrm_mod != 2'b11);
    assign modrm_reg_is_010 = (modrm_reg == 3'b010);
    assign modrm_reg_is_011 = (modrm_reg == 3'b011);

    // ============================================================
    // XMM data movement
    // ============================================================
    assign o_opcode_sse_MOVAPS   = np & esc_0f & ((op == 8'h28) | (op == 8'h29));
    assign o_opcode_sse_MOVUPS   = np & esc_0f & ((op == 8'h10) | (op == 8'h11));
    assign o_opcode_sse_MOVSS    = i_prefix_f3 & esc_0f & ((op == 8'h10) | (op == 8'h11));
    assign o_opcode_sse_MOVLPS   = np & esc_0f & ((op == 8'h13) | ((op == 8'h12) & modrm_is_mem));
    assign o_opcode_sse_MOVHPS   = np & esc_0f & ((op == 8'h17) | ((op == 8'h16) & modrm_is_mem));
    assign o_opcode_sse_MOVHLPS  = np & esc_0f & (op == 8'h12) & modrm_is_reg;
    assign o_opcode_sse_MOVLHPS  = np & esc_0f & (op == 8'h16) & modrm_is_reg;
    assign o_opcode_sse_MOVNTPS  = np & esc_0f & (op == 8'h2B);
    assign o_opcode_sse_MOVMSKPS = np & esc_0f & (op == 8'h50);

    // ============================================================
    // Scalar / packed single-precision arithmetic
    // ============================================================
    assign o_opcode_sse_ADDPS   = np & esc_0f & (op == 8'h58);
    assign o_opcode_sse_ADDSS   = i_prefix_f3 & esc_0f & (op == 8'h58);
    assign o_opcode_sse_SUBPS   = np & esc_0f & (op == 8'h5C);
    assign o_opcode_sse_SUBSS   = i_prefix_f3 & esc_0f & (op == 8'h5C);
    assign o_opcode_sse_MULPS   = np & esc_0f & (op == 8'h59);
    assign o_opcode_sse_MULSS   = i_prefix_f3 & esc_0f & (op == 8'h59);
    assign o_opcode_sse_DIVPS   = np & esc_0f & (op == 8'h5E);
    assign o_opcode_sse_DIVSS   = i_prefix_f3 & esc_0f & (op == 8'h5E);
    assign o_opcode_sse_SQRTPS  = np & esc_0f & (op == 8'h51);
    assign o_opcode_sse_SQRTSS  = i_prefix_f3 & esc_0f & (op == 8'h51);
    assign o_opcode_sse_RCPPS   = np & esc_0f & (op == 8'h53);
    assign o_opcode_sse_RCPSS   = i_prefix_f3 & esc_0f & (op == 8'h53);
    assign o_opcode_sse_RSQRTPS = np & esc_0f & (op == 8'h52);
    assign o_opcode_sse_RSQRTSS = i_prefix_f3 & esc_0f & (op == 8'h52);
    assign o_opcode_sse_MAXPS   = np & esc_0f & (op == 8'h5F);
    assign o_opcode_sse_MAXSS   = i_prefix_f3 & esc_0f & (op == 8'h5F);
    assign o_opcode_sse_MINPS   = np & esc_0f & (op == 8'h5D);
    assign o_opcode_sse_MINSS   = i_prefix_f3 & esc_0f & (op == 8'h5D);

    // ============================================================
    // Compare
    // ============================================================
    assign o_opcode_sse_CMPPS   = np & esc_0f & (op == 8'hC2);
    assign o_opcode_sse_CMPSS   = i_prefix_f3 & esc_0f & (op == 8'hC2);
    assign o_opcode_sse_COMISS  = np & esc_0f & (op == 8'h2F);
    assign o_opcode_sse_UCOMISS = np & esc_0f & (op == 8'h2E);

    // ============================================================
    // Packed logical
    // ============================================================
    assign o_opcode_sse_ANDPS  = np & esc_0f & (op == 8'h54);
    assign o_opcode_sse_ANDNPS = np & esc_0f & (op == 8'h55);
    assign o_opcode_sse_ORPS   = np & esc_0f & (op == 8'h56);
    assign o_opcode_sse_XORPS  = np & esc_0f & (op == 8'h57);

    // ============================================================
    // Unpack / shuffle
    // ============================================================
    assign o_opcode_sse_UNPCKLPS = np & esc_0f & (op == 8'h14);
    assign o_opcode_sse_UNPCKHPS = np & esc_0f & (op == 8'h15);
    assign o_opcode_sse_SHUFPS   = np & esc_0f & (op == 8'hC6);

    // ============================================================
    // Conversion
    // ============================================================
    assign o_opcode_sse_CVTPI2PS  = np & esc_0f & (op == 8'h2A);
    assign o_opcode_sse_CVTSI2SS  = i_prefix_f3 & esc_0f & (op == 8'h2A);
    assign o_opcode_sse_CVTTPS2PI = np & esc_0f & (op == 8'h2C);
    assign o_opcode_sse_CVTTSS2SI = i_prefix_f3 & esc_0f & (op == 8'h2C);
    assign o_opcode_sse_CVTPS2PI  = np & esc_0f & (op == 8'h2D);
    assign o_opcode_sse_CVTSS2SI  = i_prefix_f3 & esc_0f & (op == 8'h2D);

    // ============================================================
    // Integer SSE on MMX registers
    // ============================================================
    assign o_opcode_sse_PAVGB    = np & esc_0f & (op == 8'hE0);
    assign o_opcode_sse_PAVGW    = np & esc_0f & (op == 8'hE3);
    assign o_opcode_sse_PEXTRW   = np & esc_0f & (op == 8'hC5);
    assign o_opcode_sse_PINSRW   = np & esc_0f & (op == 8'hC4);
    assign o_opcode_sse_PMINUB   = np & esc_0f & (op == 8'hDA);
    assign o_opcode_sse_PMINSW   = np & esc_0f & (op == 8'hEA);
    assign o_opcode_sse_PMAXUB   = np & esc_0f & (op == 8'hDE);
    assign o_opcode_sse_PMAXSW   = np & esc_0f & (op == 8'hEE);
    assign o_opcode_sse_PMOVMSKB = np & esc_0f & (op == 8'hD7);
    assign o_opcode_sse_PMULHUW  = np & esc_0f & (op == 8'hE4);
    assign o_opcode_sse_PSADBW   = np & esc_0f & (op == 8'hF6);
    assign o_opcode_sse_MASKMOVQ = np & esc_0f & (op == 8'hF7);
    assign o_opcode_sse_PSHUFW   = np & esc_0f & (op == 8'h70);
    assign o_opcode_sse_MOVNTQ   = np & esc_0f & (op == 8'hE7);

    // ============================================================
    // State and prefetch
    // ============================================================
    assign o_opcode_sse_SFENCE      = np & esc_0f & (op == 8'hAE) & (modrm_reg == 3'b111) & modrm_is_reg & (modrm_rm == 3'b000);
    assign o_opcode_sse_LDMXCSR     = np & esc_0f & (op == 8'hAE) & modrm_reg_is_010;
    assign o_opcode_sse_STMXCSR     = np & esc_0f & (op == 8'hAE) & modrm_reg_is_011;
    assign o_opcode_sse_PREFETCHNTA = np & esc_0f & (op == 8'h18) & (modrm_reg == 3'b000);
    assign o_opcode_sse_PREFETCHT0  = np & esc_0f & (op == 8'h18) & (modrm_reg == 3'b001);
    assign o_opcode_sse_PREFETCHT1  = np & esc_0f & (op == 8'h18) & modrm_reg_is_010;
    assign o_opcode_sse_PREFETCHT2  = np & esc_0f & (op == 8'h18) & modrm_reg_is_011;

    // ============================================================
    // Aggregate hit
    // ============================================================
    assign o_opcode_sse_any = o_opcode_sse_MOVAPS
        | o_opcode_sse_MOVUPS
        | o_opcode_sse_MOVSS
        | o_opcode_sse_MOVLPS
        | o_opcode_sse_MOVHPS
        | o_opcode_sse_MOVHLPS
        | o_opcode_sse_MOVLHPS
        | o_opcode_sse_MOVNTPS
        | o_opcode_sse_MOVMSKPS
        | o_opcode_sse_ADDPS
        | o_opcode_sse_ADDSS
        | o_opcode_sse_SUBPS
        | o_opcode_sse_SUBSS
        | o_opcode_sse_MULPS
        | o_opcode_sse_MULSS
        | o_opcode_sse_DIVPS
        | o_opcode_sse_DIVSS
        | o_opcode_sse_SQRTPS
        | o_opcode_sse_SQRTSS
        | o_opcode_sse_RCPPS
        | o_opcode_sse_RCPSS
        | o_opcode_sse_RSQRTPS
        | o_opcode_sse_RSQRTSS
        | o_opcode_sse_MAXPS
        | o_opcode_sse_MAXSS
        | o_opcode_sse_MINPS
        | o_opcode_sse_MINSS
        | o_opcode_sse_CMPPS
        | o_opcode_sse_CMPSS
        | o_opcode_sse_COMISS
        | o_opcode_sse_UCOMISS
        | o_opcode_sse_ANDPS
        | o_opcode_sse_ANDNPS
        | o_opcode_sse_ORPS
        | o_opcode_sse_XORPS
        | o_opcode_sse_UNPCKLPS
        | o_opcode_sse_UNPCKHPS
        | o_opcode_sse_SHUFPS
        | o_opcode_sse_CVTPI2PS
        | o_opcode_sse_CVTSI2SS
        | o_opcode_sse_CVTTPS2PI
        | o_opcode_sse_CVTTSS2SI
        | o_opcode_sse_CVTPS2PI
        | o_opcode_sse_CVTSS2SI
        | o_opcode_sse_PAVGB
        | o_opcode_sse_PAVGW
        | o_opcode_sse_PEXTRW
        | o_opcode_sse_PINSRW
        | o_opcode_sse_PMINUB
        | o_opcode_sse_PMINSW
        | o_opcode_sse_PMAXUB
        | o_opcode_sse_PMAXSW
        | o_opcode_sse_PMOVMSKB
        | o_opcode_sse_PMULHUW
        | o_opcode_sse_PSADBW
        | o_opcode_sse_MASKMOVQ
        | o_opcode_sse_PSHUFW
        | o_opcode_sse_MOVNTQ
        | o_opcode_sse_SFENCE
        | o_opcode_sse_LDMXCSR
        | o_opcode_sse_STMXCSR
        | o_opcode_sse_PREFETCHNTA
        | o_opcode_sse_PREFETCHT0
        | o_opcode_sse_PREFETCHT1
        | o_opcode_sse_PREFETCHT2;

endmodule
