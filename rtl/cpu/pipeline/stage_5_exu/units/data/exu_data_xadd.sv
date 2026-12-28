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
//  File   : exu_data_xadd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  XADD execution unit exchanging the destination and source and storing their
//  sum in the destination.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate and
//  i_has_imm.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = sum; o_result.cf =
//  compute_cf_add(dest, src); o_result.pf = compute_pf(sum); o_result.af =
//  1'b0; o_result.zf = compute_zf(sum).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_xadd (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    output exu_result_t         o_result
);

    logic [31: 0] dest;
    logic [31: 0] src;
    logic [31: 0] sum;

    assign dest = i_src1_data;
    assign src = i_src2_data;
    assign sum = dest + src;

    assign o_result.result           = sum;
    assign o_result.cf               = compute_cf_add(dest, src);
    assign o_result.pf               = compute_pf(sum);
    assign o_result.af               = 1'b0;
    assign o_result.zf               = compute_zf(sum);
    assign o_result.sf               = compute_sf(sum);
    assign o_result.of               = compute_of_add(dest, src);
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
