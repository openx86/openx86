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
//  File        : exu_x87_compare_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_compare_dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_x87_compare_req.h.sv"

module exu_x87_compare_dispatch_cases (output logic done);
    initial done = 1'b0;

    logic [ 5: 0] i_subop;
    logic [79: 0] i_sti;
    logic [79: 0] i_mem;
    logic i_mem_access;
    exu_x87_compare_req_t o_req;

    exu_x87_compare_dispatch_test_adapter u_dut (
        .i_subop      (i_subop),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (o_req)
    );

    initial begin
        i_sti = 80'd1;
        i_mem = 80'd2;
        i_mem_access = 1'b1;
        i_subop = `EXE_X87_FUCOMIP;
        #1;
        if (!o_req.active || !o_req.quiet || !o_req.eflags || o_req.operand != i_mem) $fatal(1, "Dispatch mismatch");
        $display("PASS exu_x87_compare_dispatch_tb");
        done = 1'b1;
    end

endmodule
