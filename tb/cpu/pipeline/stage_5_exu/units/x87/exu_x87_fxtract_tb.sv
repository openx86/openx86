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
//  File        : exu_x87_fxtract_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_fxtract test
// ============================================================================

module exu_x87_fxtract_tb;

    logic [79: 0] i_st0;
    logic [79: 0] o_significand;
    logic [79: 0] o_exponent;
    logic [ 5: 0] o_exceptions;

    exu_x87_fxtract u_dut (
        .i_st0         (i_st0),
        .o_significand (o_significand),
        .o_exponent    (o_exponent),
        .o_exceptions  (o_exceptions)
    );

    initial begin
        i_st0 = 80'h4000_8000_0000_0000_0000;
        #1;
        if (o_significand !== 80'h3fff_8000_0000_0000_0000 || o_exponent !== 80'h3fff_8000_0000_0000_0000 || o_exceptions != 0) $fatal(1, "Extract mismatch");
        i_st0 = 80'd0;
        #1;
        if (!o_exceptions[2]) $fatal(1, "Zero exception mismatch");
        $display("PASS exu_x87_fxtract_tb");
        $finish;
    end

endmodule
