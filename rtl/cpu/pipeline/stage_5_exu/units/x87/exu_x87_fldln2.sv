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
//  File   : exu_x87_fldln2.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FLDLN2 constant load.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_round.
//
//  The output interface includes o_value.
// ============================================================================

module exu_x87_fldln2 (
    input  logic [1: 0]  i_round,
    output logic [79: 0] o_value
);

    assign o_value = ((i_round == 2'b01) || (i_round == 2'b11)) ? 80'h3ffe_b172_17f7_d1cf_79ab : 80'h3ffe_b172_17f7_d1cf_79ac;

endmodule
