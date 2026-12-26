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
//  File        : exu_x87_fld_sti_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking FLD_STI request test
// ============================================================================

`include "exu_x87_mem_req.h.sv"

module exu_x87_fld_sti_tb;

    logic [79: 0] sti;
    exu_x87_mem_req_t req;

    exu_x87_fld_sti u_dut (
        .i_sti (sti),
        .o_req (req)
    );

    initial begin
        sti = 80'd7;
        #1;
        if (req.load !== 1'b0) $fatal(1, "Request mismatch");
        if (req.store !== 1'b0) $fatal(1, "Request mismatch");
        if (req.pop !== 1'b0) $fatal(1, "Request mismatch");
        if (req.real80 !== 1'b0) $fatal(1, "Request mismatch");
        if (req.int16 !== 1'b0) $fatal(1, "Request mismatch");
        if (req.int_mode !== 1'b0) $fatal(1, "Request mismatch");
        if (req.bcd !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fldcw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fstcw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fstsw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.finit !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fclex !== 1'b0) $fatal(1, "Request mismatch");
        if (req.inc_top !== 1'b0) $fatal(1, "Request mismatch");
        if (req.dec_top !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fld_sti !== 1'b1) $fatal(1, "Request mismatch");
        if (req.stack_value !== sti) $fatal(1, "Stack value mismatch");
        $display("PASS exu_x87_fld_sti_tb");
        $finish;
    end

endmodule
