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
//  File        : exu_x87_ftst_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_ftst test
// ============================================================================

`include "exu_x87_compare_req.h.sv"

module exu_x87_ftst_tb;

    exu_x87_compare_req_t o_req;

    exu_x87_ftst u_dut (
        .o_req (o_req)
    );

    initial begin
        #1;
        if (!o_req.active || o_req.quiet != 1'b0 || o_req.eflags != 1'b0) $fatal(1, "Control mismatch");
        if (o_req.operand != 0) $fatal(1, "Zero mismatch");
        $display("PASS exu_x87_ftst_tb");
        $finish;
    end

endmodule
