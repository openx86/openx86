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
//  File        : exu_bound_check_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_bound_check test
// ============================================================================

module exu_bound_check_tb;
    logic word_mode, outside;
    logic [31: 0] value, lower, upper;

    exu_bound_check u_dut (
        .i_word    (word_mode),
        .i_value   (value),
        .i_lower   (lower),
        .i_upper   (upper),
        .o_outside (outside)
    );

    initial begin
        for (int width = 0; width < 2; width++) begin
            word_mode = width == 0;
            lower = 32'hffff_fffe;
            upper = 32'h0000_0002;
            value = 32'hffff_fffe;
            #1;
            if (outside) $fatal(1, "Lower bound mismatch");
            value = 32'd2;
            #1;
            if (outside) $fatal(1, "Upper bound mismatch");
            value = 32'd3;
            #1;
            if (!outside) $fatal(1, "Outside range mismatch");
            value = 32'hffff_fffd;
            #1;
            if (!outside) $fatal(1, "Below range mismatch");
        end
        $display("PASS exu_bound_check_tb");
        $finish;
    end
endmodule
