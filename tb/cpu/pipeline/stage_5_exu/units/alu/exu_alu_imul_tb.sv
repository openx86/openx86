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
//  File        : exu_alu_imul_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_alu_imul test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_alu_imul_tb;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic i_has_imm;
    logic [ 1: 0] i_mem_size;
    exu_result_t o_result;
    logic [31: 0] o_result_high;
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

    exu_alu_imul u_dut (
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .i_immediate   (i_immediate),
        .i_has_imm     (i_has_imm),
        .i_mem_size    (i_mem_size),
        .o_result      (o_result),
        .o_result_high (o_result_high)
    );

    initial begin
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            i_src1_data = a;
            i_src2_data = b;
            i_immediate = imm;
            i_has_imm = sel;
            i_mem_size = size;
            #1;
            begin
                logic signed [63: 0] lhs_s, rhs_s, product;
                rhs = sel ? imm : b;
                case (size)
                    2'd0: begin lhs_s = 64'($signed(a[7: 0])); rhs_s = 64'($signed(rhs[7: 0])); end
                    2'd1: begin lhs_s = 64'($signed(a[15: 0])); rhs_s = 64'($signed(rhs[15: 0])); end
                    default: begin lhs_s = 64'($signed(a)); rhs_s = 64'($signed(rhs)); end
                endcase
                product = lhs_s * rhs_s;
            if (o_result.result !== product[31: 0] ||
                    o_result_high !== (size == 2'd1 ? {16'd0, product[31: 16]} : product[63: 32]))
                    $fatal(1, "signed multiply mismatch at %0d", i);
            end
        end
        $display("PASS exu_alu_imul_tb");
        $finish;
    end

endmodule
