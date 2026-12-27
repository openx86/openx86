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
//  File        : exu_x87_fld1_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_fld1 test
// ============================================================================

module exu_x87_fld1_tb;

    logic [79: 0] o_value;

    exu_x87_fld1 u_dut (
        .o_value (o_value)
    );

    initial begin
        for (int k = 0; k < 4; k++) begin
            #1;
            if (o_value !== (80'h3fff_8000_0000_0000_0000)) $fatal(1, "Constant mismatch");
        end
        $display("PASS exu_x87_fld1_tb");
        $finish;
    end

endmodule
