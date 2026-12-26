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
//  File        : exu_x87_fyl2x_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking FYL2X special-case test
// ============================================================================

`include "exu_x87_trans_special.h.sv"

module exu_x87_fyl2x_tb;

    logic [79: 0] a;
    logic [79: 0] b;
    logic signed [31: 0] exponent;
    logic [63: 0] sig;
    logic [ 1: 0] rounding;
    exu_x87_trans_special_t result;

    exu_x87_fyl2x u_dut (
        .i_a       (a),
        .i_b       (b),
        .i_exp     (exponent),
        .i_sig     (sig),
        .i_round   (rounding),
        .o_special (result)
    );

    initial begin
        a = 80'd0;
        b = 80'h3fff_8000_0000_0000_0000;
        exponent = 32'sd0;
        sig = 64'd0;
        rounding = 2'b00;
        #1;
        if (!result.special) $fatal(1, "Expected special result");
        if (!result.flags[2] || result.result != 80'hffff_8000_0000_0000_0000) $fatal(1, "Special result mismatch");
        $display("PASS exu_x87_fyl2x_tb");
        $finish;
    end

endmodule
