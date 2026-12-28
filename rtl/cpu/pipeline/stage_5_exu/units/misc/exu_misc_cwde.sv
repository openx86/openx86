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
//  File   : exu_misc_cwde.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CWDE miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data.
//
//  The output interface includes o_result.
//
//  Continuous assignments include ax_in = i_src1_data[15: 0].
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_cwde (
    input  logic        [31: 0] i_src1_data,
    output exu_result_t         o_result
);

    logic [15: 0] ax_in;

    assign ax_in         = i_src1_data[15: 0];

    always_comb begin
        o_result = '0;
        // EAX := sign-extend AX
        o_result.result = {{16{ax_in[15]}}, ax_in};
    end

endmodule
