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
//  File   : exu_mmx_psubusw.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSUBUSW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 4 lanes of 16 bits. Independent
//  subtraction of the second lane from the first is performed in each lane.
//  Each lane is clamped to the unsigned range.
//
//  Intel Intrinsics Guide reference: _mm_subs_pu16 (PSUBUSW).
// ============================================================================

module exu_mmx_psubusw (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result = 64'd0;
        for (int i = 0; i < 4; i++) begin
            if (i_src1[i*16 +: 16] > i_src2[i*16 +: 16])
                o_result[i*16 +: 16] = i_src1[i*16 +: 16] - i_src2[i*16 +: 16];
            else
                o_result[i*16 +: 16] = 16'h0000;
        end
    end

endmodule
