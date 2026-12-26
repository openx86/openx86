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
//  File        : exu_x87_ffree_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_ffree test
// ============================================================================

module exu_x87_ffree_tb;

    logic [2: 0] i_top;
    logic [2: 0] i_index;
    logic [7: 0] o_tag_mask;

    exu_x87_ffree u_dut (
        .i_top      (i_top),
        .i_index    (i_index),
        .o_tag_mask (o_tag_mask)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            i_top = 3'(k);
            i_index = 3'd3;
            #1;
            if (o_tag_mask != ~(8'd1 << ((k + 3) % 8))) $fatal(1, "Tag mask mismatch");
        end
        $display("PASS exu_x87_ffree_tb");
        $finish;
    end

endmodule
