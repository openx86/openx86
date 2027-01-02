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
//  File        : exu_branch_count_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_branch_count_dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"

module exu_branch_count_dispatch_cases (output logic done);
    initial done = 1'b0;

    logic [ 2: 0] i_kind;
    logic i_count_zero;
    logic i_dec_zero;
    logic i_zf;
    logic [31: 0] i_dec;
    logic o_taken;
    logic o_count_we;
    logic [31: 0] o_count;
    logic o_valid;

    exu_branch_count_dispatch_test_adapter u_dut (
        .i_kind       (i_kind),
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (o_taken),
        .o_count_we   (o_count_we),
        .o_count      (o_count),
        .o_valid      (o_valid)
    );

    logic expected_valid;
    logic expected_taken;
    logic expected_we;
    logic [31: 0] expected_count;

    initial begin
        for (int kind = 0; kind < 8; kind++) begin
            for (int control = 0; control < 8; control++) begin
                i_kind = kind[2: 0];
                i_count_zero = control[0];
                i_dec_zero = control[1];
                i_zf = control[2];
                i_dec = 32'h1234_0000 + control;
                expected_valid = 1'b1;
                expected_taken = 1'b0;
                expected_we = 1'b1;
                expected_count = i_dec;
                case (i_kind)
                    `UOP_BRANCH_CXZ: begin
                        expected_taken = i_count_zero;
                        expected_we = 1'b0;
                        expected_count = 32'd0;
                    end
                    `UOP_BRANCH_LOOP: expected_taken = !i_dec_zero;
                    `UOP_BRANCH_LOOPE: expected_taken = !i_dec_zero && i_zf;
                    `UOP_BRANCH_LOOPNE: expected_taken = !i_dec_zero && !i_zf;
                    default: begin
                        expected_valid = 1'b0;
                        expected_we = 1'b0;
                        expected_count = 32'd0;
                    end
                endcase
                #1;
                if ({o_valid, o_taken, o_count_we, o_count} !==
                    {expected_valid, expected_taken, expected_we, expected_count})
                    $fatal(1, "Branch dispatch mismatch");
            end
        end
        $display("PASS exu_branch_count_dispatch_tb");
        done = 1'b1;
    end

endmodule
