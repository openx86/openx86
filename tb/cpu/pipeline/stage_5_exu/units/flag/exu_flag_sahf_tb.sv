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
//  File        : exu_flag_sahf_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_flag_sahf test
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_sahf_tb;

    logic [31: 0] i_src;
    logic i_of;
    exu_result_t o_result;

    exu_flag_sahf u_dut (
        .i_src    (i_src),
        .i_of     (i_of),
        .o_result (o_result)
    );

    initial begin
        i_src = 32'h0000_5500;
        i_of = 1'b1;
        #1;
        if (!o_result.cf || !o_result.pf || !o_result.af || !o_result.zf || o_result.sf || !o_result.of) $fatal(1, "SAHF mismatch");
        $display("PASS exu_flag_sahf_tb");
        $finish;
    end

endmodule
