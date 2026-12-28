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
//  File   : exu_mmx_pcmpgtb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PCMPGTB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation compares corresponding 8-bit lanes for signed greater-than,
//  with the first lane compared against the second. Each matching lane becomes
//  all ones; each other lane becomes zero.
//
//  Intel Intrinsics Guide reference: _mm_cmpgt_pi8 (PCMPGTB).
// ============================================================================

module exu_mmx_pcmpgtb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [ 7: 0] s8_a;
    logic signed [ 7: 0] s8_b;

    always_comb begin
        o_result = 64'd0;
        s8_a     = 8'sd0;
        s8_b     = 8'sd0;
        for (int i = 0; i < 8; i++) begin
            s8_a               = $signed(i_src1[i*8 +: 8]);
            s8_b               = $signed(i_src2[i*8 +: 8]);
            o_result[i*8 +: 8] = (s8_a > s8_b) ? 8'hFF : 8'h00;
        end
    end

endmodule
