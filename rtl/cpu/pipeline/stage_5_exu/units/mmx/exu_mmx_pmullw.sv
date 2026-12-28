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
//  File   : exu_mmx_pmullw.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PMULLW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  Corresponding 16-bit lanes are multiplied. The low 16 bits of each product
//  are retained in the result.
//
//  Intel Intrinsics Guide reference: _mm_mullo_pi16 (PMULLW).
// ============================================================================

module exu_mmx_pmullw (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic [31: 0] mul_tmp;

    always_comb begin
        o_result = 64'd0;
        mul_tmp  = 32'd0;
        for (int i = 0; i < 4; i++) begin
            mul_tmp              = i_src1[i*16 +: 16] * i_src2[i*16 +: 16];
            o_result[i*16 +: 16] = mul_tmp[15: 0];
        end
    end

endmodule
