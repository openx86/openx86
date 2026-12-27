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
//  File        : exu_misc_daa_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_misc_daa execution unit test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_misc_reference.svh"

module exu_misc_daa_tb;
    logic [31: 0] src1_data;
    logic af;
    logic cf;
    logic [ 1: 0] mem_size;
    logic [31: 0] cpuid_eax;
    exu_result_t result;
    exu_result_t expected;

    exu_misc_daa u_dut (
        .i_src1_data (src1_data),
        .i_af        (af),
        .i_cf        (cf),
        .o_result    (result)
    );
    exu_misc_reference u_reference (
        .i_src1_data (src1_data),
        .i_src2_data (32'd0),
        .i_immediate (32'(`MISC_SUB_DAA)),
        .i_has_imm   (1'b0),
        .i_af        (af),
        .i_cf        (cf),
        .i_mem_size  (mem_size),
        .i_cpuid_eax (cpuid_eax),
        .o_result    (expected)
    );

    initial begin
        for (int k = 0; k < 32; k++) begin
            src1_data = (k == 0) ? 32'd0 : 32'h9e37_79b9 * k;
            af = 1'(k);
            cf = 1'(k >> 1);
            mem_size = 2'(k >> 2);
            cpuid_eax = 32'h1234_5678 ^ k;
            #1;
            if (result !== expected) $fatal(1, "Result mismatch");
        end
        $display("PASS exu_misc_daa_tb");
        $finish;
    end

endmodule
