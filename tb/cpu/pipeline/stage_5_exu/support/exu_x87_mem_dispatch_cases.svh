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
//  File        : exu_x87_mem_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking x87 memory request dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_x87_mem_req.h.sv"

module exu_x87_mem_dispatch_cases (output logic done);
    initial done = 1'b0;

    logic [ 5: 0] subop;
    logic [10: 0] opcode;
    logic [79: 0] sti;
    exu_x87_mem_req_t req;

    exu_x87_mem_dispatch_test_adapter u_dut (
        .i_subop  (subop),
        .i_opcode (opcode),
        .i_sti    (sti),
        .o_req    (req)
    );

    initial begin
        subop = `EXE_X87_FISTP16;
        opcode = 11'd0;
        sti = 80'd9;
        #1;
        if (!req.store || !req.pop || !req.int_mode || !req.int16) $fatal(1, "Store mismatch");
        subop = `EXE_X87_FNOP;
        opcode = 11'h720;
        #1;
        if (!req.load || !req.bcd) $fatal(1, "BCD mismatch");
        subop = `EXE_X87_FLD_STI;
        #1;
        if (!req.fld_sti || req.stack_value != sti) $fatal(1, "Stack load mismatch");
        $display("PASS exu_x87_mem_dispatch_tb");
        done = 1'b1;
    end

endmodule
