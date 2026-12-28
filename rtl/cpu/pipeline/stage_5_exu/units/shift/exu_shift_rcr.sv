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
//  File   : exu_shift_rcr.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  RCR execution unit performing rotate-right-through-carry with width-correct
//  masking and flag updates.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_has_imm, i_cf and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result = rotate_through_carry(i_src1_data,
//  rotate_count, i_mem_size, i_cf, 1'b1); masked_count =
//  exu_select_count(i_has_imm, i_immediate, i_src2_data); rotate_count =
//  carry_rotate_count(masked_count, i_mem_size).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift_rcr (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    input  logic                i_cf,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [ 4: 0] masked_count;
    logic [ 4: 0] rotate_count;

    assign masked_count = exu_select_count(i_has_imm, i_immediate, i_src2_data);
    assign rotate_count = carry_rotate_count(masked_count, i_mem_size);
    assign o_result     = rotate_through_carry(i_src1_data, rotate_count, i_mem_size, i_cf, 1'b1);

endmodule
