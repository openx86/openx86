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
//  File   : exu_misc_bswap.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  BSWAP miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The four bytes of the 32-bit operand appear in reverse order in the result.
//
//  Intel Intrinsics Guide reference: _bswap (BSWAP).
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_bswap (
    input  logic        [31: 0] i_src1_data,
    output exu_result_t         o_result
);

    always_comb begin
        o_result        = '0;
        o_result.result = {i_src1_data[ 7: 0], i_src1_data[15: 8],
                           i_src1_data[23: 16], i_src1_data[31: 24]};
    end

endmodule
