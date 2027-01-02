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
//  File        : exu_mmx_integration_cases.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Check integrated mmx execution units
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_mmx_integration_cases (output logic done);
    logic [ 63: 0] i_mmx_dest_val;
    logic [  7: 0] i_mmx_imm8;
    logic [ 63: 0] i_mmx_src_val;
    logic [  7: 0] i_mmx_subop;
    logic [ 63: 0] o_mmx_result;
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

    exu_mmx_integration_test_adapter u_dut (
        .i_mmx_dest_val (i_mmx_dest_val),
        .i_mmx_imm8     (i_mmx_imm8),
        .i_mmx_src_val  (i_mmx_src_val),
        .i_mmx_subop    (i_mmx_subop),
        .o_mmx_result   (o_mmx_result)
    );

    initial begin
        done = 1'b0;
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            rhs = sel ? imm : b;
            i_mmx_dest_val = '0;
            i_mmx_imm8 = '0;
            i_mmx_src_val = '0;
            i_mmx_subop = '0;
            #1;
                i_mmx_dest_val = {a, b};
                i_mmx_src_val = {b, imm};
                i_mmx_imm8 = imm[7: 0];
                case (i % 6)
                    0: i_mmx_subop = `MMX_OP_PADDB;
                    1: i_mmx_subop = `MMX_OP_PSUBB;
                    2: i_mmx_subop = `MMX_OP_PAND;
                    3: i_mmx_subop = `MMX_OP_PANDN;
                    4: i_mmx_subop = `MMX_OP_PXOR;
                    default: i_mmx_subop = 8'hff;
                endcase
                #1;
                begin
                    logic [63: 0] expected;
                    case (i % 6)
                        0, 1: begin
                            for (int k = 0; k < 8; k++) begin
                                if (i % 6 == 0)
                                    expected[k*8 +: 8] = i_mmx_dest_val[k*8 +: 8] + i_mmx_src_val[k*8 +: 8];
                                else
                                    expected[k*8 +: 8] = i_mmx_dest_val[k*8 +: 8] - i_mmx_src_val[k*8 +: 8];
                            end
                        end
                        2: expected = i_mmx_dest_val & i_mmx_src_val;
                        3: expected = ~i_mmx_dest_val & i_mmx_src_val;
                        4: expected = i_mmx_dest_val ^ i_mmx_src_val;
                        default: expected = 64'd0;
                    endcase
                    if (o_mmx_result !== expected) $fatal(1, "MMX dispatch mismatch at %0d", i);
                end
        end
        done = 1'b1;
    end

endmodule
