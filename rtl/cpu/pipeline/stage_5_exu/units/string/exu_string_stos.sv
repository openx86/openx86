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
//  File   : exu_string_stos.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  STOS string memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_hold, i_suppress, i_done, i_src_addr, i_di,
//  i_data, i_src2, among others.
//
//  The output interface includes o_req.
//
//  Selection logic uses case decoding on i_size.
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_stos (
    input  logic                    i_hold,
    input  logic                    i_suppress,
    input  logic                    i_done,
    input  logic            [31: 0] i_src_addr,
    input  logic            [31: 0] i_di,
    input  logic            [31: 0] i_data,
    input  logic            [31: 0] i_src2,
    input  logic            [1: 0]  i_size,
    output exu_string_req_t         o_req
);

    always_comb begin
        o_req = '0;
        if (i_hold) begin
            o_req.valid        = !i_done;
            o_req.address      = i_di;
            o_req.write_enable = 1'b1;
            o_req.data         = i_data;
        end else if (!i_suppress) begin
            o_req.valid        = 1'b1;
            o_req.address      = i_src_addr;
            o_req.write_enable = 1'b1;
            case (i_size)
                2'b00: o_req.data = {24'd0, i_src2[7: 0]};
                2'b01: o_req.data = {16'd0, i_src2[15: 0]};
                default: o_req.data = i_src2;
            endcase
        end
    end

endmodule
