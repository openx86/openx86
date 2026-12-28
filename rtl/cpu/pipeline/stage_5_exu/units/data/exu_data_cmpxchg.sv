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
//  File   : exu_data_cmpxchg.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CMPXCHG execution unit comparing the accumulator with the destination and
//  exchanging on equality.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate and
//  i_has_imm.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  compute_cf_sub(dest, accumulator); o_result.pf = compute_pf(diff);
//  o_result.af = 1'b0; o_result.zf = compute_zf(diff).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_cmpxchg (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    output exu_result_t         o_result
);

    logic [31: 0] dest;
    logic [31: 0] accumulator;
    logic [31: 0] diff;
    logic         equal;
    logic [31: 0] result;

    assign dest = i_src1_data;
    assign accumulator = i_src2_data;
    assign diff = dest - accumulator;
    assign equal = (dest == accumulator);
    assign result = equal ? i_src2_data : i_src1_data;

    assign o_result.result           = result;
    assign o_result.cf               = compute_cf_sub(dest, accumulator);
    assign o_result.pf               = compute_pf(diff);
    assign o_result.af               = 1'b0;
    assign o_result.zf               = compute_zf(diff);
    assign o_result.sf               = compute_sf(diff);
    assign o_result.of               = compute_of_sub(dest, accumulator);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
