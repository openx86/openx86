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
//  File        : exu_mmx_emms_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_mmx_emms test
// ============================================================================

module exu_mmx_emms_tb;

    logic [7: 0] o_tag_mask;

    exu_mmx_emms u_dut (
        .o_tag_mask (o_tag_mask)
    );

    initial begin
        #1;
        if (o_tag_mask != 8'd0) $fatal(1, "EMMS mask mismatch");
        $display("PASS exu_mmx_emms_tb");
        $finish;
    end

endmodule
