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
//  File   : exu_x87_fxch.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Exchange x87 stack operands.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0 and i_sti.
//
//  The output interface includes o_st0 and o_sti.
//
//  Continuous assignments include o_st0 = i_sti; o_sti = i_st0.
// ============================================================================

module exu_x87_fxch (
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_sti,
    output logic [79: 0] o_st0,
    output logic [79: 0] o_sti
);

    assign o_st0 = i_sti;
    assign o_sti = i_st0;

endmodule
