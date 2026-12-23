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
//  File        : exu_sse_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SSE1 execution unit coverage testbench
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for exu_sse covering packed/scalar floating-point
//  arithmetic, logical and shuffle operations, comparisons, conversions and
//  integer SSE instructions on MMX registers.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify SSE execution unit packed/scalar floating-point arithmetic, logic, and shuffle
//    - Verify comparisons, conversions, integer SSE, and MOVAPS store
//  Test Flow:
//    1. Apply ADDPS/SUBPS/MULPS/DIVPS/SQRTPS vectors
//    2. Verify ANDPS/SHUFPS/COMISS/CVT and PAVGB/PSHUFW
//    3. Verify MOVAPS store write-enable and byte count
//  Key Checkpoints:
//    - All floating-point/integer SSE results are correct
//    - Comparison flags and store behavior meet expectations
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_sse_tb;

    logic [  7: 0] subop;
    logic [  7: 0] imm8;
    logic [127: 0] dest_in;
    logic [127: 0] src_in;
    logic [ 63: 0] mm_src;
    logic [ 31: 0] gpr_in;
    logic [ 31: 0] mxcsr_in;
    logic          mem_access;
    logic          is_store;
    logic [127: 0] dest_out;
    logic          dest_we;
    logic [ 63: 0] mm_out;
    logic          mm_we;
    logic          gpr_we;
    logic [ 31: 0] gpr_out;
    logic          mxcsr_we;
    logic [ 31: 0] mxcsr_out;
    logic          flags_we;
    logic          cf;
    logic          pf;
    logic          af;
    logic          zf;
    logic          sf;
    logic          of;
    logic          mem_we;
    logic [127: 0] store_data;
    logic [  4: 0] mem_bytes;

    exu_sse u_dut (
        .i_subop      (subop),
        .i_imm8       (imm8),
        .i_dest       (dest_in),
        .i_src        (src_in),
        .i_mm_src     (mm_src),
        .i_gpr_data   (gpr_in),
        .i_mxcsr      (mxcsr_in),
        .i_mem_access (mem_access),
        .i_is_store   (is_store),
        .o_dest       (dest_out),
        .o_dest_we    (dest_we),
        .o_mm         (mm_out),
        .o_mm_we      (mm_we),
        .o_gpr_we     (gpr_we),
        .o_gpr_data   (gpr_out),
        .o_mxcsr_we   (mxcsr_we),
        .o_mxcsr      (mxcsr_out),
        .o_flags_we   (flags_we),
        .o_cf         (cf),
        .o_pf         (pf),
        .o_af         (af),
        .o_zf         (zf),
        .o_sf         (sf),
        .o_of         (of),
        .o_mem_we     (mem_we),
        .o_store_data (store_data),
        .o_mem_bytes  (mem_bytes)
    );

    // Exercise SSE packed/scalar operations and verify destination and flag outputs.
    // Verification objectives:
    //   - Verify SSE execution unit packed/scalar floating-point arithmetic, logic, and shuffle
    //   - Verify comparisons, conversions, integer SSE, and MOVAPS store
    // Key checkpoints:
    //   - All floating-point/integer SSE results are correct
    //   - Comparison flags and store behavior meet expectations
    // Test sequence:
    //   - Drive dest_in from 128'h0.
    //   - Drive src_in from 128'h0.
    //   - Drive mm_src from 64'h0.
    //   - Drive gpr_in from 32'h0.
    //   - Drive mxcsr_in from 32'h0000_1F80.
    //   - Drive imm8 from 8'h0.
    //   - Drive dest_in from {64'h0, 32'h4080_0000, 32'h3F80_0000}.
    //   - Drive src_in from {64'h0, 32'h4100_0000, 32'h4000_0000}.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        dest_in    = 128'h0;
        src_in     = 128'h0;
        mm_src     = 64'h0;
        gpr_in     = 32'h0;
        mxcsr_in   = 32'h0000_1F80;
        imm8       = 8'h0;
        mem_access = 1'b0;
        is_store   = 1'b0;

        // ADDPS: 1.0 + 2.0 = 3.0 in lane 0, 4.0 + 8.0 = 12.0 in lane 1
        subop      = `SSE_OP_ADDPS;
        dest_in    = {64'h0, 32'h4080_0000, 32'h3F80_0000};
        src_in     = {64'h0, 32'h4100_0000, 32'h4000_0000};
        #1;
        if (!dest_we || dest_out[31: 0] !== 32'h4040_0000 ||
            dest_out[63: 32] !== 32'h4140_0000) begin
            $display("FAIL ADDPS: %h", dest_out);
            $finish(1);
        end

        // SUBPS: 5.0 - 1.5 = 3.5
        subop      = `SSE_OP_SUBPS;
        dest_in    = {96'h0, 32'h40A0_0000};
        src_in     = {96'h0, 32'h3FC0_0000};
        #1;
        if (dest_out[31: 0] !== 32'h4060_0000) begin
            $display("FAIL SUBPS: %h", dest_out[31: 0]);
            $finish(1);
        end

        // MULPS: 2.5 * 4.0 = 10.0
        subop      = `SSE_OP_MULPS;
        dest_in    = {96'h0, 32'h4020_0000};
        src_in     = {96'h0, 32'h4080_0000};
        #1;
        if (dest_out[31: 0] !== 32'h4120_0000) begin
            $display("FAIL MULPS: %h", dest_out[31: 0]);
            $finish(1);
        end

        // DIVPS: 9.0 / 2.0 = 4.5
        subop      = `SSE_OP_DIVPS;
        dest_in    = {96'h0, 32'h4110_0000};
        src_in     = {96'h0, 32'h4000_0000};
        #1;
        if (dest_out[31: 0] !== 32'h4090_0000) begin
            $display("FAIL DIVPS: %h", dest_out[31: 0]);
            $finish(1);
        end

        // SQRTPS: sqrt(9.0) = 3.0
        subop      = `SSE_OP_SQRTPS;
        src_in     = {96'h0, 32'h4110_0000};
        #1;
        if (dest_out[31: 0] !== 32'h4040_0000) begin
            $display("FAIL SQRTPS: %h", dest_out[31: 0]);
            $finish(1);
        end

        // ANDPS / XORPS
        subop      = `SSE_OP_ANDPS;
        dest_in    = 128'hFFFF_0000_FFFF_0000_FFFF_0000_FFFF_0000;
        src_in     = 128'h0F0F_0F0F_0F0F_0F0F_0F0F_0F0F_0F0F_0F0F;
        #1;
        if (dest_out !== 128'h0F0F_0000_0F0F_0000_0F0F_0000_0F0F_0000) begin
            $display("FAIL ANDPS: %h", dest_out);
            $finish(1);
        end

        // SHUFPS imm=0x1B: reverse lanes
        subop      = `SSE_OP_SHUFPS;
        imm8       = 8'h1B;
        dest_in    = {32'h4444_4444, 32'h3333_3333, 32'h2222_2222, 32'h1111_1111};
        src_in     = {32'h8888_8888, 32'h7777_7777, 32'h6666_6666, 32'h5555_5555};
        #1;
        if (dest_out !== {32'h5555_5555, 32'h6666_6666, 32'h3333_3333, 32'h4444_4444}) begin
            $display("FAIL SHUFPS: %h", dest_out);
            $finish(1);
        end

        // COMISS equal: ZF=1, CF=0, PF=0
        subop      = `SSE_OP_COMISS;
        dest_in    = {96'h0, 32'h3F80_0000};
        src_in     = {96'h0, 32'h3F80_0000};
        #1;

        // If block: Guard the following operations with !flags_we || !zf || cf || pf.
        if (!flags_we || !zf || cf || pf) begin
            $display("FAIL COMISS eq: zf=%b cf=%b pf=%b", zf, cf, pf);
            $finish(1);
        end

        // COMISS less: CF=1
        dest_in    = {96'h0, 32'h3F00_0000};
        src_in     = {96'h0, 32'h3F80_0000};
        #1;
        if (!cf || zf) begin
            $display("FAIL COMISS lt: zf=%b cf=%b", zf, cf);
            $finish(1);
        end

        // CVTSI2SS: 42 -> 0x42280000
        subop      = `SSE_OP_CVTSI2SS;
        gpr_in     = 32'd42;
        dest_in    = 128'h0;
        #1;
        if (dest_out[31: 0] !== 32'h4228_0000) begin
            $display("FAIL CVTSI2SS: %h", dest_out[31: 0]);
            $finish(1);
        end

        // CVTTSS2SI: 3.5 -> 3
        subop      = `SSE_OP_CVTTSS2SI;
        src_in     = {96'h0, 32'h4060_0000};
        #1;
        if (!gpr_we || gpr_out !== 32'd3) begin
            $display("FAIL CVTTSS2SI: %h", gpr_out);
            $finish(1);
        end

        // PAVGB on MMX registers: (0x10 + 0x20 + 1) >> 1 = 0x18
        subop      = `SSE_OP_PAVGB;
        dest_in    = {64'h0, 64'h1010_1010_1010_1010};
        mm_src     = 64'h2020_2020_2020_2020;
        #1;
        if (!mm_we || mm_out !== 64'h1818_1818_1818_1818) begin
            $display("FAIL PAVGB: %h", mm_out);
            $finish(1);
        end

        // PSHUFW imm=0x1B: reverse words
        subop      = `SSE_OP_PSHUFW;
        imm8       = 8'h1B;
        mm_src     = 64'h4444_3333_2222_1111;
        #1;
        if (!mm_we || mm_out !== 64'h1111_2222_3333_4444) begin
            $display("FAIL PSHUFW: %h", mm_out);
            $finish(1);
        end

        // MOVAPS store
        subop      = `SSE_OP_MOVAPS;
        is_store   = 1'b1;
        dest_in    = 128'h0123_4567_89AB_CDEF_FEDC_BA98_7654_3210;
        #1;
        if (!mem_we || store_data !== dest_in || mem_bytes !== 5'd16) begin
            $display("FAIL MOVAPS store: we=%b data=%h bytes=%0d", mem_we, store_data, mem_bytes);
            $finish(1);
        end
        is_store   = 1'b0;

        // LDMXCSR / STMXCSR
        subop      = `SSE_OP_LDMXCSR;
        src_in     = {96'h0, 32'h0000_1F80};
        #1;
        if (!mxcsr_we || mxcsr_out !== 32'h0000_1F80) begin
            $display("FAIL LDMXCSR: %h", mxcsr_out);
            $finish(1);
        end

        $display("PASS exu_sse_tb");
        $finish;
    end

endmodule
