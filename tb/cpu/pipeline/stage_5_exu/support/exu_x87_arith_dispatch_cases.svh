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
//  File        : exu_x87_arith_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking x87 arithmetic dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_x87_arith_req.h.sv"

module exu_x87_arith_dispatch_cases (output logic done);
    initial done = 1'b0;
    logic [ 5: 0] subop;
    logic [10: 0] opcode;
    logic [79: 0] st0;
    logic [79: 0] sti;
    logic [79: 0] st1;
    logic [79: 0] mem;
    logic mem_access;
    exu_x87_arith_req_t req;

    exu_x87_arith_dispatch_test_adapter u_dut (
        .i_subop      (subop),
        .i_opcode     (opcode),
        .i_st0        (st0),
        .i_sti        (sti),
        .i_st1        (st1),
        .i_mem        (mem),
        .i_mem_access (mem_access),
        .o_req        (req)
    );

    initial begin
        st0 = 80'd1;
        sti = 80'd2;
        st1 = 80'd3;
        mem = 80'd4;
        mem_access = 1'b1;
        opcode = 11'd0;
        subop = `EXE_X87_FSUBRP;
        #1;
        if (!req.sub || !req.pop || !req.dst_sti || req.lhs != st0 || req.rhs != sti)
            $fatal(1, "Reverse pop mismatch");
        subop = `EXE_X87_FADD;
        #1;
        if (!req.add || req.lhs != st0 || req.rhs != mem) $fatal(1, "Memory operand mismatch");
        subop = `EXE_X87_FNOP;
        opcode = 11'h1f5;
        #1;
        if (!req.rem_nearest || req.rhs != st1) $fatal(1, "Alias mismatch");
        opcode = 11'h1e5;
        #1;
        if (req != '0) $fatal(1, "Unexpected alias");
        $display("PASS exu_x87_arith_dispatch_tb");
        done = 1'b1;
    end

endmodule
