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
//  File   : exu_mmx_emms.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Clear the shared x87 tag mask.
// ----------------------------------------------------------------------------
//  Description:
//  The operation ends use of the MMX register state by marking the shared x87
//  register tags empty. This unit supplies the tag mask used by the
//  surrounding execution logic.
//
//  Intel Intrinsics Guide reference: _mm_empty (EMMS).
// ============================================================================

module exu_mmx_emms (
    output logic [7: 0] o_tag_mask
);

    assign o_tag_mask = 8'd0;

endmodule
