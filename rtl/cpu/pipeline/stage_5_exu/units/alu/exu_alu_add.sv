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
//  File   : exu_alu_add.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  ADD execution unit computing two-operand addition and generating carry,
//  overflow, parity and sign/zero flags.
// ----------------------------------------------------------------------------
//  Description:
//  Adds the first operand to the selected register or immediate operand.
//
//  The 32-bit sum feeds the result and the parity, zero and sign helpers.
//  Carry, auxiliary carry and overflow are computed from the operands.
//
//  The unit has no clocked state. Its result structure carries the computed
//  data and flags. Memory request fields are driven to zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_add (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    output exu_result_t         o_result
);

    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [31: 0] sum;

    assign src1 = i_src1_data;
    assign src2 = exu_select_src2(i_has_imm, i_immediate, i_src2_data);
    assign sum = src1 + src2;

    assign o_result.result           = sum;
    assign o_result.cf               = compute_cf_add(src1, src2);
    assign o_result.pf               = compute_pf(sum);
    assign o_result.af               = compute_af(src1, src2, 1'b0);
    assign o_result.zf               = compute_zf(sum);
    assign o_result.sf               = compute_sf(sum);
    assign o_result.of               = compute_of_add(src1, src2);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
