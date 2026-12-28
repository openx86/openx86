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
//  File   : exu_mmx_psubsb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSUBSB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 8 lanes of 8 bits. Independent
//  subtraction of the second lane from the first is performed in each lane.
//  Each lane is clamped to the signed range.
//
//  Intel Intrinsics Guide reference: _mm_subs_pi8 (PSUBSB).
// ============================================================================

module exu_mmx_psubsb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [ 7: 0] s8_a;
    logic signed [ 7: 0] s8_b;
    logic signed [ 8: 0] s8_diff;

    function automatic logic [ 7: 0] f_sat_s8(input logic signed [32: 0] val);
        if (val > 33'sd127)
            f_sat_s8 = 8'h7F;
        else if (val < -33'sd128)
            f_sat_s8 = 8'h80;
        else
            f_sat_s8 = val[ 7: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        s8_a     = 8'sd0;
        s8_b     = 8'sd0;
        s8_diff  = 9'sd0;
        for (int i = 0; i < 8; i++) begin
            s8_a               = $signed(i_src1[i*8 +: 8]);
            s8_b               = $signed(i_src2[i*8 +: 8]);
            s8_diff            = s8_a - s8_b;
            o_result[i*8 +: 8] = f_sat_s8({{24{s8_diff[8]}}, s8_diff});
        end
    end

endmodule
