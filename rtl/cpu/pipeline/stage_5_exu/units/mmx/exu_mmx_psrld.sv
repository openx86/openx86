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
//  File   : exu_mmx_psrld.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRLD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 32-bit lane right by the count supplied by the
//  second operand, using zero fill. Counts at or above the lane width produce
//  the corresponding fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_srl_pi32 (PSRLD).
// ============================================================================

module exu_mmx_psrld (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic [ 7: 0] shamt;
    logic [31: 0] sh32;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        sh32     = 32'd0;
        shamt    = (|i_src2[63: 8]) ? 8'hff : i_src2[7: 0];
        for (int i = 0; i < 2; i++) begin
            sh32 = i_src1[i*32 +: 32];
            if (shamt >= 8'd32)
                o_result[i*32 +: 32] = 32'h0000_0000;
            else
                o_result[i*32 +: 32] = sh32 >> shamt[4: 0];
        end
    end

endmodule
