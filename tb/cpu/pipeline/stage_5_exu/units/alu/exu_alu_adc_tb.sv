// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_alu_adc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_alu_adc test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_alu_adc_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic i_cf;
    logic i_has_imm;
    exu_result_t o_result;
    logic [31: 0] a;
    logic [31: 0] b;
    logic [31: 0] imm;
    logic [31: 0] calc;
    logic [31: 0] rhs;
    logic [32: 0] wide;
    logic [4: 0] flags;
    logic [4: 0] count;
    logic [1: 0] size;
    logic sel;

    exu_alu_adc u_dut (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (o_result)
    );

    initial begin
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            rhs = sel ? imm : b;
            i_src1_data = a;
            i_src2_data = b;
            i_immediate = imm;
            i_cf = flags[0];
            i_has_imm = sel;
            #1;
            calc = a + rhs + 32'(i_cf);
            wide = {1'b0, a} + {1'b0, rhs} + 33'(i_cf);
            if (o_result.result !== (calc)) $fatal(1, "result mismatch at %0d", i);
            if (o_result.pf !== (~^calc[7: 0])) $fatal(1, "pf mismatch at %0d", i);
            if (o_result.zf !== (calc == 32'd0)) $fatal(1, "zf mismatch at %0d", i);
            if (o_result.sf !== (calc[31])) $fatal(1, "sf mismatch at %0d", i);
            if (o_result.cf !== (wide[32])) $fatal(1, "cf mismatch at %0d", i);
            if (o_result.of !== ((!(a[31] ^ rhs[31]) & (a[31] ^ calc[31])))) $fatal(1, "of mismatch at %0d", i);
            if (o_result.af !== (a[4] ^ rhs[4] ^ calc[4])) $fatal(1, "af mismatch at %0d", i);
        end
        $display("PASS exu_alu_adc_tb");
        $finish;
    end

endmodule
