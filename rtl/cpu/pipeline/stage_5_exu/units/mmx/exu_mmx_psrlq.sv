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
//  File   : exu_mmx_psrlq.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PSRLQ execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The operation shifts each 64-bit lane right by the count supplied by the
//  second operand, using zero fill. Counts at or above the lane width produce
//  the corresponding fully filled lane.
//
//  Intel Intrinsics Guide reference: _mm_srl_si64 (PSRLQ).
// ============================================================================

module exu_mmx_psrlq (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic [ 7: 0] shamt;
    logic [63: 0] sh64;

    always_comb begin
        o_result = 64'd0;
        shamt    = 8'd0;
        sh64     = 64'd0;
        shamt    = (|i_src2[63: 8]) ? 8'hff : i_src2[7: 0];
        sh64     = i_src1;
        if (shamt >= 8'd64)
            o_result = 64'd0;
        else
            o_result = sh64 >> shamt[5: 0];
    end

endmodule
