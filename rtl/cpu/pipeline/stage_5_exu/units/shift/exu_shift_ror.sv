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
//  File   : exu_shift_ror.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  ROR execution unit performing width-correct rotate-right with carry and
//  overflow flag updates.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_has_imm and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  (shift_count != 5'd0) ? result_msb : 1'b0; o_result.pf = 1'b0; o_result.af
//  = 1'b0; o_result.zf = 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift_ror (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [31: 0] shift_operand;
    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic [ 4: 0] shift_count;
    logic [ 5: 0] effective_count;
    logic [ 5: 0] operand_width;
    logic [31: 0] rotated_value;
    logic [31: 0] result;
    logic         result_msb;
    logic         result_below_msb;

    assign mem_size_is_byte  = (i_mem_size == 2'b00);
    assign mem_size_is_word  = (i_mem_size == 2'b01);
    assign shift_operand     = exu_width_mask(i_src1_data, i_mem_size);
    assign shift_count       = exu_select_count(i_has_imm, i_immediate, i_src2_data);
    assign effective_count   = exu_rotate_count(shift_count, i_mem_size);
    assign operand_width     = mem_size_is_byte ? 6'd8 :
                               mem_size_is_word ? 6'd16 : 6'd32;
    assign rotated_value     = (shift_operand >> effective_count) |
                               (shift_operand << (operand_width - effective_count));
    assign result            = (effective_count == 6'd0) ? shift_operand : rotated_value;
    assign result_msb        = mem_size_is_byte ? result[ 7] :
                               mem_size_is_word ? result[15] : result[31];
    assign result_below_msb  = mem_size_is_byte ? result[ 6] :
                               mem_size_is_word ? result[14] : result[30];

    assign o_result.result           = result;
    assign o_result.cf               = (shift_count != 5'd0) ? result_msb : 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = (shift_count == 5'd1) ? (result_msb ^ result_below_msb) : 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
