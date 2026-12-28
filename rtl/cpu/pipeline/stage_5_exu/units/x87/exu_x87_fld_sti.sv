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
//  File   : exu_x87_fld_sti.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FLD_STI memory or state request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_sti.
//
//  The output interface includes o_req.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fld_sti (
    input  logic             [79: 0] i_sti,
    output exu_x87_mem_req_t         o_req
);

    always_comb begin
        o_req             = '0;
        o_req.fld_sti     = 1'b1;
        o_req.stack_value = i_sti;
    end

endmodule
