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
//  File   : exu_data_movbe.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational MOVBE execution unit. Byte-swaps 16-bit or 32-bit data for
//  MOVBE loads and stores without modifying EFLAGS.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data and i_mem_size.
//
//  The output interface includes o_result.
//
//  Selection logic uses case decoding on i_mem_size.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  1'b0; o_result.pf = 1'b0; o_result.af = 1'b0; o_result.zf = 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_movbe (
    input  logic        [31: 0] i_src1_data,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [31: 0] result;

    always_comb begin
        unique case (i_mem_size)
            2'b01:   result = {16'h0, i_src1_data[ 7: 0], i_src1_data[15: 8]};
            default: result = {i_src1_data[ 7: 0], i_src1_data[15: 8],
                               i_src1_data[23: 16], i_src1_data[31: 24]};
        endcase
    end

    assign o_result.result           = result;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
