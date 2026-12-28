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
//  File   : exu_x87_ffree.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Clear the selected x87 register tag.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_top and i_index.
//
//  The output interface includes o_tag_mask.
//
//  Continuous assignments include o_tag_mask = ~(8'b0000_0001 <<
//  physical_index); physical_index = i_top + i_index.
// ============================================================================

module exu_x87_ffree (
    input  logic [2: 0] i_top,
    input  logic [2: 0] i_index,
    output logic [7: 0] o_tag_mask
);

    logic [2: 0] physical_index;
    assign physical_index = i_top + i_index;
    assign o_tag_mask     = ~(8'b0000_0001 << physical_index);

endmodule
