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
//  File   : exu_mmx_psubsw.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSUBSW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 4 lanes of 16 bits. Independent
//  subtraction of the second lane from the first is performed in each lane.
//  Each lane is clamped to the signed range.
//
//  Intel Intrinsics Guide reference: _mm_subs_pi16 (PSUBSW).
// ============================================================================

module exu_mmx_psubsw (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic signed [16: 0] s16_diff;

    function automatic logic [15: 0] f_sat_s16(input logic signed [32: 0] val);
        if (val > 33'sd32767)
            f_sat_s16 = 16'h7FFF;
        else if (val < -33'sd32768)
            f_sat_s16 = 16'h8000;
        else
            f_sat_s16 = val[15: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        s16_a    = 16'sd0;
        s16_b    = 16'sd0;
        s16_diff = 17'sd0;
        for (int i = 0; i < 4; i++) begin
            s16_a                = $signed(i_src1[i*16 +: 16]);
            s16_b                = $signed(i_src2[i*16 +: 16]);
            s16_diff             = s16_a - s16_b;
            o_result[i*16 +: 16] = f_sat_s16({{16{s16_diff[16]}}, s16_diff});
        end
    end

endmodule
