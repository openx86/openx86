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
//  File   : exu_flag_sahf.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Store AH into status flags.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src and i_of.
//
//  The output interface includes o_result.
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_sahf (
    input  logic        [31: 0] i_src,
    input  logic                i_of,
    output exu_result_t         o_result
);

    always_comb begin
        o_result    = '0;
        o_result.cf = i_src[8];
        o_result.pf = i_src[10];
        o_result.af = i_src[12];
        o_result.zf = i_src[14];
        o_result.sf = i_src[15];
        o_result.of = i_of;
    end

endmodule
