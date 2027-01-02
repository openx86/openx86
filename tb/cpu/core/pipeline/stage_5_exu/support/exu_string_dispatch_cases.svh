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
//  File        : exu_string_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking string dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_string_req.h.sv"

module exu_string_dispatch_cases (output logic done);
    initial done = 1'b0;

    logic [ 2: 0] kind;
    exu_string_req_t req;

    exu_string_dispatch_test_adapter u_dut (
        .i_kind     (kind),
        .i_hold     (1'b0),
        .i_phase    (1'b0),
        .i_suppress (1'b0),
        .i_done     (1'b0),
        .i_src_addr ('0),
        .i_si       ('0),
        .i_di       ('0),
        .i_port     ('0),
        .i_data     ('0),
        .i_src1     ('0),
        .i_src2     ('0),
        .i_size     ('0),
        .o_req      (req)
    );

    initial begin
        kind = `STRING_KIND_INS;
        #1;
        if (!req.valid || !req.io_access) $fatal(1, "Input dispatch mismatch");
        kind = `STRING_KIND_STOS;
        #1;
        if (!req.valid || !req.write_enable) $fatal(1, "Store dispatch mismatch");
        $display("PASS exu_string_dispatch_tb");
        done = 1'b1;
    end

endmodule
