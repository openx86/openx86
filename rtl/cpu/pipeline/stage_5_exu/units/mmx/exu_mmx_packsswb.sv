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
//  File   : exu_mmx_packsswb.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MMX PACKSSWB execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1 and i_src2.
//
//  The output interface includes o_result.
//
//  Helper functions used by the module include f_sat_s8.
// ============================================================================

module exu_mmx_packsswb (
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    output logic [63: 0] o_result
);

    logic signed [15: 0] s16_a;

    function automatic logic [ 7: 0] f_sat_s8(input logic signed [32: 0] val);
        if (val > 33'sd127)
            f_sat_s8 = 8'h7F;
        else if (val < -33'sd128)
            f_sat_s8 = 8'h80;
        else
            f_sat_s8 = val[ 7: 0];
    endfunction

    always_comb begin
        o_result = 64'd0;
        s16_a    = 16'sd0;
        for (int i = 0; i < 4; i++) begin
            s16_a                  = $signed(i_src1[i*16 +: 16]);
            o_result[i*8 +: 8]     = f_sat_s8({{17{s16_a[15]}}, s16_a});
            s16_a                  = $signed(i_src2[i*16 +: 16]);
            o_result[(i+4)*8 +: 8] = f_sat_s8({{17{s16_a[15]}}, s16_a});
        end
    end

endmodule
