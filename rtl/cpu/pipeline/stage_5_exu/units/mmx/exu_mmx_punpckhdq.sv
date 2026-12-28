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
//  File   : exu_mmx_punpckhdq.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PUNPCKHDQ execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation takes 32-bit elements from the upper halves of both operands
//  and alternates elements from the first and second operands in the 64-bit
//  result.
//
//  Intel Intrinsics Guide reference: _mm_unpackhi_pi32 (PUNPCKHDQ).
// ============================================================================

module exu_mmx_punpckhdq (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result         = 64'd0;
        o_result[31:  0] = i_src1[63: 32];
        o_result[63: 32] = i_src2[63: 32];
    end

endmodule
