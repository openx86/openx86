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
//  File        : exu_string_compare_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_string_compare test
// ============================================================================

`include "exu_common.h.sv"

module exu_string_compare_tb;
    logic [31: 0] lhs, rhs;
    logic [ 1: 0] size;
    exu_result_t result;

    exu_string_compare u_dut (
        .i_lhs    (lhs),
        .i_rhs    (rhs),
        .i_size   (size),
        .o_result (result)
    );

    initial begin
        for (int n = 0; n < 3; n++) begin
            size = n[1: 0];
            lhs = n == 0 ? 32'h0000_0080 : n == 1 ? 32'h0000_8000 : 32'h8000_0000;
            rhs = 32'd0;
            #1;
            if (!result.sf || result.zf || result.cf) $fatal(1, "Sign mismatch");
            rhs = lhs;
            #1;
            if (!result.zf || result.cf || result.of || result.af) $fatal(1, "Equal mismatch");
            lhs = 32'd0;
            rhs = 32'd1;
            #1;
            if (!result.cf || !result.sf || !result.af || result.zf) $fatal(1, "Borrow mismatch");
        end
        $display("PASS exu_string_compare_tb");
        $finish;
    end
endmodule
