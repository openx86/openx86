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
//  File        : exu_misc_nop_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_misc_nop test
// ============================================================================

module exu_misc_nop_tb;
    logic [31: 0] result;

    exu_misc_nop u_dut (
        .o_result (result)
    );

    initial begin
        #1;
        if (result !== 32'd0) $fatal(1, "NOP mismatch");
        $display("PASS exu_misc_nop_tb");
        $finish;
    end
endmodule
