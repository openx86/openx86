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
//  File        : exu_x87_alu_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 arithmetic special-value tests
// ============================================================================

`timescale 1ns/1ns
module exu_x87_alu_tb;
    logic add_op;
    logic sub_op;
    logic mul_op;
    logic div_op;
    logic [1: 0] rc;
    logic [79: 0] a;
    logic [79: 0] b;
    logic [79: 0] result;
    logic div_zero;
    logic invalid;

    exu_x87_alu dut (
        .i_op_add     (add_op),
        .i_op_sub     (sub_op),
        .i_op_mul     (mul_op),
        .i_op_div     (div_op),
        .i_round_mode (rc),
        .i_st0        (a),
        .i_sti        (b),
        .o_result     (result),
        .o_divide_by_zero (div_zero),
        .o_invalid_op (invalid)
    );

    task automatic check(input logic [3: 0] op, input logic [1: 0] mode,
                         input logic [79: 0] lhs, input logic [79: 0] rhs,
                         input logic [79: 0] expected, input logic ze, input logic ie);
        {add_op, sub_op, mul_op, div_op} = op;
        rc = mode;
        a = lhs;
        b = rhs;
        #1;
        if (result !== expected || div_zero !== ze || invalid !== ie)
            $fatal(1, "FAIL x87 op=%b a=%h b=%h result=%h ze=%b ie=%b", op, a, b, result, div_zero, invalid);
    endtask

    initial begin
        check(4'b1000, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h4000_8000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b1000, 2'b01, 80'hbfff_8000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h8000_0000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0100, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h7fff_8000_0000_0000_0000,
              80'hffff_8000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0010, 2'b00, 80'h8000_0000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h8000_0000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0001, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h8000_0000_0000_0000_0000,
              80'hffff_8000_0000_0000_0000, 1'b1, 1'b0);
        check(4'b0001, 2'b00, 80'd0, 80'd0, 80'hffff_c000_0000_0000_0000, 1'b0, 1'b1);
        check(4'b1000, 2'b00, 80'h7fff_8000_0000_0000_0001, 80'd0,
              80'h7fff_c000_0000_0000_0001, 1'b0, 1'b1);
        $display("PASS exu_x87_alu_tb");
        $finish;
    end
endmodule
