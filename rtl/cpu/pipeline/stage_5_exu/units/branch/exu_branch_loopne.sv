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
//  File   : exu_branch_loopne.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  LOOPNE count branch.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_count_zero, i_dec_zero, i_zf and i_dec.
//
//  The output interface includes o_taken, o_count_we and o_count.
//
//  Continuous assignments include o_taken = !i_dec_zero && !i_zf; o_count_we =
//  1'b1; o_count = i_dec.
// ============================================================================

module exu_branch_loopne (
    input  logic         i_count_zero,
    input  logic         i_dec_zero,
    input  logic         i_zf,
    input  logic [31: 0] i_dec,
    output logic         o_taken,
    output logic         o_count_we,
    output logic [31: 0] o_count
);

    assign o_taken    = !i_dec_zero && !i_zf;
    assign o_count_we = 1'b1;
    assign o_count    = i_dec;

endmodule
