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
//  File   : exu_mmx_paddusb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PADDUSB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit operands are divided into 8 lanes of 8 bits. Independent
//  addition is performed in each lane. Each lane is clamped to the unsigned
//  range.
//
//  Intel Intrinsics Guide reference: _mm_adds_pu8 (PADDUSB).
// ============================================================================

module exu_mmx_paddusb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic [ 8: 0] u8_sum;

    function automatic logic [ 7: 0] f_sat_us8(input logic [ 8: 0] val);
        if (val[8])
            f_sat_us8 = 8'hFF;
        else
            f_sat_us8 = val[7: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        u8_sum   = 9'd0;
        for (int i = 0; i < 8; i++) begin
            u8_sum             = {1'b0, i_src1[i*8 +: 8]} + {1'b0, i_src2[i*8 +: 8]};
            o_result[i*8 +: 8] = f_sat_us8(u8_sum);
        end
    end

endmodule
