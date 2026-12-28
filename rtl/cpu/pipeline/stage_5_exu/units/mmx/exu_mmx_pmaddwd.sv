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
//  File   : exu_mmx_pmaddwd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PMADDWD execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  Signed 16-bit lane pairs are multiplied to obtain 32-bit products. Adjacent
//  products are added to form each 32-bit result lane.
//
//  Intel Intrinsics Guide reference: _mm_madd_pi16 (PMADDWD).
// ============================================================================

module exu_mmx_pmaddwd (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic signed [31: 0] pmadd_tmp;
    logic signed [32: 0] pmadd_acc;

    always_comb begin
        o_result  = 64'd0;
        s16_a     = 16'sd0;
        s16_b     = 16'sd0;
        pmadd_tmp = 32'sd0;
        pmadd_acc = 33'sd0;
        for (int i = 0; i < 2; i++) begin
            pmadd_acc = 33'sd0;
            for (int j = 0; j < 2; j++) begin
                s16_a     = $signed(i_src1[(i*2+j)*16 +: 16]);
                s16_b     = $signed(i_src2[(i*2+j)*16 +: 16]);
                pmadd_tmp = s16_a * s16_b;
                pmadd_acc = pmadd_acc + {{1{pmadd_tmp[31]}}, pmadd_tmp};
            end
            o_result[i*32 +: 32] = pmadd_acc[31: 0];
        end
    end

endmodule
