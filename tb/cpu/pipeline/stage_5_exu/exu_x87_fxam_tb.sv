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
//  File        : exu_x87_fxam_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_fxam test
// ============================================================================

module exu_x87_fxam_tb;

    logic i_tag;
    logic [79: 0] i_st0;
    logic [ 2: 0] o_class;

    exu_x87_fxam u_dut (
        .i_tag   (i_tag),
        .i_st0   (i_st0),
        .o_class (o_class)
    );

    initial begin
        i_tag = 1'b0;
        i_st0 = 80'd0;
        #1;
        if (o_class != 3'b101) $fatal(1, "Empty mismatch");
        i_tag = 1'b1;
        #1;
        if (o_class != 3'b100) $fatal(1, "Zero mismatch");
        i_st0 = 80'h3fff_8000_0000_0000_0000;
        #1;
        if (o_class != 3'b010) $fatal(1, "Normal mismatch");
        $display("PASS exu_x87_fxam_tb");
        $finish;
    end

endmodule
