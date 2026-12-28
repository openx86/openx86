// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : exu_alu_dec.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  DEC execution unit decrementing a 8/16/32-bit operand by one while
//  preserving CF.
// ----------------------------------------------------------------------------
//  Description:
//  Decrements the first operand by one.
//
//  The result and arithmetic flags are produced combinationally. The incoming
//  carry flag is preserved.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_dec (
    input  logic        [31: 0] i_src1_data,
    input  logic                i_cf,
    output exu_result_t         o_result
);

    logic [31: 0] operand;
    logic [31: 0] result;

    assign operand = i_src1_data;
    assign result = operand - 32'd1;

    assign o_result.result           = result;
    assign o_result.cf               = i_cf;
    assign o_result.pf               = compute_pf(result);
    assign o_result.af               = compute_af(operand, 32'd1, 1'b1);
    assign o_result.zf               = compute_zf(result);
    assign o_result.sf               = compute_sf(result);
    assign o_result.of               = compute_of_dec(operand);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
