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
//  File   : exu_mmx_packssdw.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PACKSSDW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The signed 32-bit elements from both operands are narrowed to 16 bits and
//  packed into the result. Values outside the signed destination range are
//  clamped to its limits.
//
//  Intel Intrinsics Guide reference: _mm_packs_pi32 (PACKSSDW).
// ============================================================================

module exu_mmx_packssdw (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [31: 0] s32_a;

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
        s32_a    = 32'sd0;
        for (int i = 0; i < 2; i++) begin
            s32_a                    = $signed(i_src1[i*32 +: 32]);
            o_result[i*16 +: 16]     = f_sat_s16({s32_a[31], s32_a});
            s32_a                    = $signed(i_src2[i*32 +: 32]);
            o_result[(i+2)*16 +: 16] = f_sat_s16({s32_a[31], s32_a});
        end
    end

endmodule
