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
//  File   : exu_mmx_punpcklwd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PUNPCKLWD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation takes 16-bit elements from the lower halves of both operands
//  and alternates elements from the first and second operands in the 64-bit
//  result.
//
//  Intel Intrinsics Guide reference: _mm_unpacklo_pi16 (PUNPCKLWD).
// ============================================================================

module exu_mmx_punpcklwd (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result = 64'd0;
        for (int i = 0; i < 2; i++) begin
            o_result[(i*2)*16   +: 16] = i_src1[i*16 +: 16];
            o_result[(i*2+1)*16 +: 16] = i_src2[i*16 +: 16];
        end
    end

endmodule
