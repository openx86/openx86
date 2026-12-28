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
//  File   : exu_mmx_pcmpgtd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PCMPGTD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation compares corresponding 32-bit lanes for signed greater-than,
//  with the first lane compared against the second. Each matching lane becomes
//  all ones; each other lane becomes zero.
//
//  Intel Intrinsics Guide reference: _mm_cmpgt_pi32 (PCMPGTD).
// ============================================================================

module exu_mmx_pcmpgtd (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [31: 0] s32_a;
    logic signed [31: 0] s32_b;

    always_comb begin
        o_result = 64'd0;
        s32_a    = 32'sd0;
        s32_b    = 32'sd0;
        for (int i = 0; i < 2; i++) begin
            s32_a                = $signed(i_src1[i*32 +: 32]);
            s32_b                = $signed(i_src2[i*32 +: 32]);
            o_result[i*32 +: 32] = (s32_a > s32_b) ? 32'hFFFF_FFFF : 32'h0000_0000;
        end
    end

endmodule
