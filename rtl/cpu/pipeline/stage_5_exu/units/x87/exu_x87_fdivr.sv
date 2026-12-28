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
//  File   : exu_x87_fdivr.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FDIVR operand selection and arithmetic request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0, i_sti, i_mem and i_mem_access.
//
//  The output interface includes o_req.
//
//  Continuous assignments include o_req.lhs = (i_mem_access ? i_mem : i_sti);
//  o_req.rhs = i_st0; o_req.add = 1'b0; o_req.sub = 1'b0; o_req.mul = 1'b0.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fdivr (
    input  logic               [79: 0] i_st0,
    input  logic               [79: 0] i_sti,
    input  logic               [79: 0] i_mem,
    input  logic                       i_mem_access,
    output exu_x87_arith_req_t         o_req
);

    assign o_req.lhs         = (i_mem_access ? i_mem : i_sti);
    assign o_req.rhs         = i_st0;
    assign o_req.add         = 1'b0;
    assign o_req.sub         = 1'b0;
    assign o_req.mul         = 1'b0;
    assign o_req.div         = 1'b1;
    assign o_req.sqrt        = 1'b0;
    assign o_req.round       = 1'b0;
    assign o_req.rem         = 1'b0;
    assign o_req.rem_nearest = 1'b0;
    assign o_req.scale       = 1'b0;
    assign o_req.dst_sti     = 1'b0;
    assign o_req.pop         = 1'b0;

endmodule
