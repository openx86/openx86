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
//  File   : exu_data_xadd_lane.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  XADD width-aware execution.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_a, i_b, i_byte, i_word and i_sign_index.
//
//  The output interface includes o_result and o_equal.
//
//  Continuous assignments include o_equal = i_a == i_b; arithmetic = {1'b0,
//  i_a} + {1'b0, i_b}.
// ============================================================================

`include "exu_common.h.sv"

module exu_data_xadd_lane (
    input  logic        [31: 0] i_a,
    input  logic        [31: 0] i_b,
    input  logic                i_byte,
    input  logic                i_word,
    input  logic        [4: 0]  i_sign_index,
    output exu_result_t         o_result,
    output logic                o_equal
);

    logic [32: 0] arithmetic;

    assign arithmetic = {1'b0, i_a} + {1'b0, i_b};
    assign o_equal    = i_a == i_b;

    always_comb begin
        o_result        = '0;
        o_result.result = arithmetic[31: 0];
        o_result.cf     = (i_byte ? arithmetic[8] : i_word ? arithmetic[16] : arithmetic[32]);
        o_result.pf     = compute_pf(arithmetic[31: 0]);
        o_result.af     = i_a[4] ^ i_b[4] ^ arithmetic[4];
        o_result.zf     = i_byte ? arithmetic[7: 0] == 8'h00 :
                      i_word ? arithmetic[15: 0] == 16'h0000 : arithmetic[31: 0] == 32'd0;
        o_result.sf = arithmetic[i_sign_index];
        o_result.of = (i_a[i_sign_index] == i_b[i_sign_index]) &&
                      (arithmetic[i_sign_index] != i_a[i_sign_index]);
    end
endmodule
