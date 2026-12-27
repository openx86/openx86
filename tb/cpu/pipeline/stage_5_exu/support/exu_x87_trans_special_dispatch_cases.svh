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
//  File        : exu_x87_trans_special_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking transcendental special-case dispatch test
// ============================================================================

`include "exu_x87_trans_special.h.sv"

`include "tb/cpu/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"

module exu_x87_trans_special_dispatch_cases (output logic done);
    initial done = 1'b0;

    logic [ 3: 0] op;
    logic [79: 0] a;
    logic [79: 0] b;
    exu_x87_trans_special_t result;

    exu_x87_trans_special_dispatch_test_adapter u_dut (
        .i_op      (op),
        .i_a       (a),
        .i_b       (b),
        .i_exp     (32'sd0),
        .i_sig     (64'd0),
        .i_round   (2'b00),
        .o_special (result)
    );

    initial begin
        a = 80'd0;
        b = 80'h3fff_8000_0000_0000_0000;
        op = 4'hf;
        #1;
        if (result.result != b) $fatal(1, "Cosine dispatch mismatch");
        op = 4'h1;
        #1;
        if (!result.flags[2]) $fatal(1, "Log dispatch mismatch");
        op = 4'h4;
        #1;
        if (!result.flags[0]) $fatal(1, "Invalid dispatch mismatch");
        $display("PASS exu_x87_trans_special_dispatch_tb");
        done = 1'b1;
    end

endmodule
