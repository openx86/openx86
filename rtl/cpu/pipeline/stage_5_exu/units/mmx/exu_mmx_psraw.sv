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
//  File   : exu_mmx_psraw.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRAW execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 16-bit lane right by the count supplied by the
//  second operand, using sign extension. Counts at or above the lane width
//  produce the corresponding fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_sra_pi16 (PSRAW).
// ============================================================================

module exu_mmx_psraw (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic [ 7: 0] shamt;
    logic signed [15: 0] s16_a;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        s16_a    = 16'sd0;
        shamt    = (|i_src2[63: 8]) ? 8'hff : i_src2[7: 0];
        for (int i = 0; i < 4; i++) begin
            s16_a = $signed(i_src1[i*16 +: 16]);
            if (shamt >= 8'd16)
                o_result[i*16 +: 16] = {16{s16_a[15]}};
            else
                o_result[i*16 +: 16] = s16_a >>> shamt[3: 0];
        end
    end

endmodule
