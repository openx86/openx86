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
//  File   : exu_mmx_pandn.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PANDN execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation works on the complete 64-bit MMX value. The first operand is
//  inverted before its bits are combined with the second using AND.
//
//  Intel Intrinsics Guide reference: _mm_andnot_si64 (PANDN).
// ============================================================================

module exu_mmx_pandn (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result = 64'd0;
        o_result = (~i_src1) & i_src2;
    end

endmodule
