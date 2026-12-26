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
//  File        : exu_x87_compare_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_compare test
// ============================================================================

module exu_x87_compare_tb;

    logic [79: 0] i_st0;
    logic [79: 0] i_operand;
    logic i_active;
    logic i_quiet;
    logic o_unordered;
    logic o_equal;
    logic o_less;
    logic [ 5: 0] o_exceptions;

    exu_x87_compare u_dut (
        .i_st0        (i_st0),
        .i_operand    (i_operand),
        .i_active     (i_active),
        .i_quiet      (i_quiet),
        .o_unordered  (o_unordered),
        .o_equal      (o_equal),
        .o_less       (o_less),
        .o_exceptions (o_exceptions)
    );

    initial begin
        i_st0 = 80'h3fff_8000_0000_0000_0000;
        i_operand = 80'h4000_8000_0000_0000_0000;
        i_active = 1'b1;
        i_quiet = 1'b0;
        #1;
        if (!o_less || o_equal || o_unordered || o_exceptions != 0) $fatal(1, "Compare mismatch");
        i_operand = i_st0;
        #1;
        if (!o_equal || o_less) $fatal(1, "Equal mismatch");
        $display("PASS exu_x87_compare_tb");
        $finish;
    end

endmodule
