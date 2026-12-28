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
//  File   : exu_string_cmps.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CMPS string memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_hold, i_phase, i_suppress, i_done,
//  i_src_addr, i_si and i_di.
//
//  The output interface includes o_req.
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_cmps (
    input  logic                    i_hold,
    input  logic                    i_phase,
    input  logic                    i_suppress,
    input  logic                    i_done,
    input  logic            [31: 0] i_src_addr,
    input  logic            [31: 0] i_si,
    input  logic            [31: 0] i_di,
    output exu_string_req_t         o_req
);

    always_comb begin
        o_req = '0;
        if (i_hold) begin
            o_req.valid   = !i_done;
            o_req.address = i_phase ? i_di : i_si;
        end else if (!i_suppress) begin
            o_req.valid   = 1'b1;
            o_req.address = i_src_addr;
        end
    end

endmodule
