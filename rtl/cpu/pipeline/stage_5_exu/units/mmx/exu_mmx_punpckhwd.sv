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
//  File   : exu_mmx_punpckhwd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PUNPCKHWD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The upper two 16-bit elements of each 64-bit operand are interleaved. The
//  result alternates an element from the first operand with one from the
//  second.
//
//  Intel Intrinsics Guide reference: _mm_unpackhi_epi16 (PUNPCKHWD, 128-bit
//  form; equivalent lane operation).
// ============================================================================

module exu_mmx_punpckhwd (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result = 64'd0;
        for (int i = 0; i < 2; i++) begin
            o_result[(i*2)*16   +: 16] = i_src1[(i+2)*16 +: 16];
            o_result[(i*2+1)*16 +: 16] = i_src2[(i+2)*16 +: 16];
        end
    end

endmodule
