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
//  File        : exu_shift_sar_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Check arithmetic right shifts across operand sizes and counts.
// ----------------------------------------------------------------------------
//  Module Overview:
//  Unit testbench for the EXU arithmetic right shift path checking SAR
//  results and flags across operand sizes and shift counts.
// ============================================================================

`timescale 1ns/1ns
`include "exu_common.h.sv"

module exu_shift_sar_tb;
    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [31: 0] immediate;
    logic         has_imm;
    logic [ 1: 0] mem_size;
    exu_result_t  result;

    exu_shift_sar dut (
        .i_src1_data (src1),
        .i_src2_data (src2),
        .i_immediate (immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (mem_size),
        .o_result    (result)
    );

    task automatic check_shift(input logic [31: 0] operand, input int width,
                               input int count, input bit use_imm);
        logic signed [31: 0] extended;
        logic signed [31: 0] expected;
        logic                carry;
        int                  masked_count;
        begin
            src1      = operand;
            src2      = use_imm ? 32'h0000_001f : 32'(count);
            immediate = use_imm ? 32'(count) : 32'h0000_001f;
            has_imm   = use_imm;
            case (width)
                8: begin
                    mem_size = 2'b00;
                    extended = $signed({{24{operand[7]}}, operand[7: 0]});
                end
                16: begin
                    mem_size = 2'b01;
                    extended = $signed({{16{operand[15]}}, operand[15: 0]});
                end
                default: begin
                    mem_size = 2'b10;
                    extended = $signed(operand);
                end
            endcase
            masked_count = count & 31;
            expected     = extended >>> masked_count;
            carry        = (masked_count != 0) ? extended[masked_count - 1] : 1'b0;
            #1;
            if (result.result !== $unsigned(expected))
                $fatal(1, "FAIL SAR width=%0d src=%h count=%0d got=%h expected=%h",
                       width, operand, count, result.result, expected);
            if (masked_count != 0 &&
                (result.cf !== carry || result.zf !== (expected == 0) ||
                 result.sf !== expected[31] || result.pf !== ~^expected[7: 0]))
                $fatal(1, "FAIL SAR flags width=%0d src=%h count=%0d", width, operand, count);
            if (masked_count == 1 && result.of !== 1'b0)
                $fatal(1, "FAIL SAR overflow");
        end
    endtask

    initial begin
        for (int value = 0; value < 256; value++)
            for (int count = 0; count < 32; count++) begin
                check_shift({24'h5aa5_c3, 8'(value)}, 8, count, 1'b0);
                check_shift({24'ha55a_3c, 8'(value)}, 8, count, 1'b1);
            end
        for (int count = 0; count < 64; count++) begin
            check_shift(32'h1234_8000, 16, count, 1'b0);
            check_shift(32'hffff_7fff, 16, count, 1'b1);
            check_shift(32'h1234_ffff, 16, count, 1'b1);
            check_shift(32'h8000_0001, 32, count, 1'b0);
            check_shift(32'h7fff_ffff, 32, count, 1'b1);
            check_shift(32'hffff_ffff, 32, count, 1'b1);
        end
        $display("exu_shift_sar_tb PASS");
        $finish;
    end
endmodule
