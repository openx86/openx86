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
//  File        : exu_x87_fsubr_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking FSUBR request test
// ============================================================================

`include "exu_x87_arith_req.h.sv"

module exu_x87_fsubr_tb;
    logic [79: 0] st0;
    logic [79: 0] sti;
    logic [79: 0] mem;
    logic         mem_access;
    exu_x87_arith_req_t req;

    exu_x87_fsubr u_dut (
        .i_st0        (st0),
        .i_sti        (sti),
        .i_mem        (mem),
        .i_mem_access (mem_access),
        .o_req        (req)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            st0 = 80'(k + 1);
            sti = 80'(k + 2);
            mem = 80'(k + 3);
            mem_access = 1'(k);
            #1;
            if (req.lhs !== (mem_access ? mem : sti) || req.rhs !== st0) $fatal(1, "Operand mismatch");
            if (req.sub !== 1'b1 || req.dst_sti !== 1'b0 || req.pop !== 1'b0) $fatal(1, "Control mismatch");
            if (req.add !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.mul !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.div !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.sqrt !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.round !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.rem !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.rem_nearest !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.scale !== 1'b0) $fatal(1, "Unexpected operation");
        end
        $display("PASS exu_x87_fsubr_tb");
        $finish;
    end

endmodule
