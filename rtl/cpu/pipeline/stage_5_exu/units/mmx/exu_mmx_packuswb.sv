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
//  File   : exu_mmx_packuswb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PACKUSWB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The signed 16-bit elements from both operands are narrowed to 8 bits and
//  packed into the result. Values outside the unsigned destination range are
//  clamped to its limits.
//
//  Intel Intrinsics Guide reference: _mm_packs_pu16 (PACKUSWB).
// ============================================================================

module exu_mmx_packuswb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [15: 0] s16_a;

    always_comb begin
        o_result = 64'd0;
        s16_a    = 16'sd0;
        for (int i = 0; i < 4; i++) begin
            s16_a = $signed(i_src1[i*16 +: 16]);
            if (s16_a < 0)
                o_result[i*8 +: 8] = 8'h00;
            else if (s16_a > 16'sd255)
                o_result[i*8 +: 8] = 8'hFF;
            else
                o_result[i*8 +: 8] = s16_a[7: 0];
            s16_a = $signed(i_src2[i*16 +: 16]);
            if (s16_a < 0)
                o_result[(i+4)*8 +: 8] = 8'h00;
            else if (s16_a > 16'sd255)
                o_result[(i+4)*8 +: 8] = 8'hFF;
            else
                o_result[(i+4)*8 +: 8] = s16_a[7: 0];
        end
    end

endmodule
