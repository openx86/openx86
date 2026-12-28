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
//  File   : exu_bound_check.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Signed BOUND range check.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_word, i_value, i_lower and i_upper.
//
//  The output interface includes o_outside.
// ============================================================================

module exu_bound_check (
    input  logic         i_word,
    input  logic [31: 0] i_value,
    input  logic [31: 0] i_lower,
    input  logic [31: 0] i_upper,
    output logic         o_outside
);

    assign o_outside = i_word ?
        (($signed(i_value[15: 0]) < $signed(i_lower[15: 0])) ||
         ($signed(i_value[15: 0]) > $signed(i_upper[15: 0]))) :
        (($signed(i_value) < $signed(i_lower)) || ($signed(i_value) > $signed(i_upper)));
endmodule
