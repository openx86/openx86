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
//  File        : exu_x87_fxch_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_fxch test
// ============================================================================

module exu_x87_fxch_tb;

    logic [79: 0] i_st0;
    logic [79: 0] i_sti;
    logic [79: 0] o_st0;
    logic [79: 0] o_sti;

    exu_x87_fxch u_dut (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_st0 (o_st0),
        .o_sti (o_sti)
    );

    initial begin
        i_st0 = 80'd1;
        i_sti = 80'd2;
        #1;
        if (o_st0 != i_sti || o_sti != i_st0) $fatal(1, "Exchange mismatch");
        $display("PASS exu_x87_fxch_tb");
        $finish;
    end

endmodule
