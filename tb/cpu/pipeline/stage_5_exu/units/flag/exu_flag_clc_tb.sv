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
//  File        : exu_flag_clc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_flag_clc execution unit test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_flag_ctrl_reference.svh"

module exu_flag_clc_tb;
    logic cf;
    logic pf;
    logic af;
    logic zf;
    logic sf;
    logic of;
    exu_result_t result;
    exu_result_t expected;

    exu_flag_clc u_dut (
        .i_cf     (cf),
        .i_pf     (pf),
        .i_af     (af),
        .i_zf     (zf),
        .i_sf     (sf),
        .i_of     (of),
        .o_result (result)
    );
    exu_flag_ctrl_reference u_reference (
        .i_cf        (cf),
        .i_pf        (pf),
        .i_af        (af),
        .i_zf        (zf),
        .i_sf        (sf),
        .i_of        (of),
        .i_immediate (32'h0000_0001),
        .o_result    (expected)
    );

    initial begin
        for (int k = 0; k < 32; k++) begin
            cf = 1'(k >> 0);
            pf = 1'(k >> 1);
            af = 1'(k >> 2);
            zf = 1'(k >> 3);
            sf = 1'(k >> 4);
            of = 1'(k >> 5);
            #1;
            if (result !== expected) $fatal(1, "Result mismatch");
        end
        $display("PASS exu_flag_clc_tb");
        $finish;
    end

endmodule
