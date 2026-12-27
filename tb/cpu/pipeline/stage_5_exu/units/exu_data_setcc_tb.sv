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
//  File        : exu_data_setcc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_data_setcc test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_data_setcc_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic i_has_imm;
    logic [ 3: 0] i_tttn;
    logic i_cf;
    logic i_pf;
    logic i_zf;
    logic i_sf;
    logic i_of;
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

    exu_data_setcc u_dut (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (o_result)
    );

    initial begin
        for (int i = 0; i < 512; i++) begin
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
            i_has_imm = sel;
            i_tttn = 4'(i);
            i_cf = flags[0];
            i_pf = flags[1];
            i_zf = flags[3];
            i_sf = flags[2];
            i_of = flags[4];
            #1;
            if (o_result.result !== (exu_tb_condition(4'(i), flags) ? 32'd1 : 32'd0)) $fatal(1, "result mismatch at %0d", i);
        end
        $display("PASS exu_data_setcc_tb");
        $finish;
    end

endmodule
