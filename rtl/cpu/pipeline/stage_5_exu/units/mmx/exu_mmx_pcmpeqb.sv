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
//  File   : exu_mmx_pcmpeqb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PCMPEQB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation compares corresponding 8-bit lanes for equality. Each
//  matching lane becomes all ones; each other lane becomes zero.
//
//  Intel Intrinsics Guide reference: _mm_cmpeq_pi8 (PCMPEQB).
// ============================================================================

module exu_mmx_pcmpeqb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    always_comb begin
        o_result = 64'd0;
        for (int i = 0; i < 8; i++)
            o_result[i*8 +: 8] = (i_src1[i*8 +: 8] == i_src2[i*8 +: 8]) ? 8'hFF : 8'h00;
    end

endmodule
