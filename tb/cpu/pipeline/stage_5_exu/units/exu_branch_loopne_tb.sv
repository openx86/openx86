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
//  File        : exu_branch_loopne_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_branch_loopne test
// ============================================================================

module exu_branch_loopne_tb;

    logic i_count_zero;
    logic i_dec_zero;
    logic i_zf;
    logic [31: 0] i_dec;
    logic o_taken;
    logic o_count_we;
    logic [31: 0] o_count;

    exu_branch_loopne u_dut (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (o_taken),
        .o_count_we   (o_count_we),
        .o_count      (o_count)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            {i_count_zero, i_dec_zero, i_zf} = 3'(k);
            i_dec = 32'h1234_5678;
            #1;
            if (o_taken !== (!i_dec_zero && !i_zf) || o_count_we != 1'b1 || o_count != i_dec) $fatal(1, "Branch mismatch");
        end
        $display("PASS exu_branch_loopne_tb");
        $finish;
    end

endmodule
