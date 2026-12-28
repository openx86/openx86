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
//  File   : exu_x87_fxam.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Classify the x87 stack top.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_tag and i_st0.
//
//  The output interface includes o_class.
// ============================================================================

module exu_x87_fxam (
    input  logic         i_tag,
    input  logic [79: 0] i_st0,
    output logic [2: 0]  o_class
);

    always_comb begin
        if (!i_tag)
            o_class = 3'b101;
        else if (i_st0[78: 64] == 15'd0)
            o_class = (|i_st0[63: 0]) ? 3'b110 : 3'b100;
        else if (!i_st0[63])
            o_class = 3'b000;
        else if (i_st0[78: 64] == 15'h7fff)
            o_class = (|i_st0[62: 0]) ? 3'b001 : 3'b011;
        else
            o_class = 3'b010;
    end

endmodule
