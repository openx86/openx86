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
//  File   : exu_misc_aam.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  AAM miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; aam_remainder =
//  al_in % 8'd10.
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_aam (
    input  logic        [31: 0] i_src1_data,
    output exu_result_t         o_result
);

    logic [ 7: 0] al_in;
    logic [ 7: 0] aam_remainder;

    assign al_in         = i_src1_data[ 7: 0];
    assign aam_remainder = al_in % 8'd10;

    always_comb begin
        o_result = '0;
        // AH := AL / 10; AL := AL % 10 (imm default 0x0A)
        o_result.result = {16'h0, al_in / 8'd10, aam_remainder};
        o_result.zf     = (aam_remainder == 8'h00);
        o_result.sf     = 1'b0;
    end

endmodule
