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
//  File        : exu_bit_mem_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Memory-form bit operation dispatch
// ============================================================================

`include "exu_common.h.sv"

module exu_bit_mem_dispatch (
    input  logic [ 5: 0] i_opcode,
    input  logic [31: 0] i_operand,
    input  logic [ 4: 0] i_index,
    output logic [31: 0] o_result,
    output logic         o_cf
);

    exu_result_t result_bt;
    exu_bit_bt u_bt (
        .i_src1_data (i_operand),
        .i_src2_data ({27'd0, i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (result_bt)
    );
    exu_result_t result_bts;
    exu_bit_bts u_bts (
        .i_src1_data (i_operand),
        .i_src2_data ({27'd0, i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (result_bts)
    );
    exu_result_t result_btr;
    exu_bit_btr u_btr (
        .i_src1_data (i_operand),
        .i_src2_data ({27'd0, i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (result_btr)
    );
    exu_result_t result_btc;
    exu_bit_btc u_btc (
        .i_src1_data (i_operand),
        .i_src2_data ({27'd0, i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (result_btc)
    );

    always_comb begin
        o_result = i_operand;
        o_cf     = result_bt.cf;
        case (i_opcode)
            `UOP_BTS: o_result = result_bts.result;
            `UOP_BTR: o_result = result_btr.result;
            `UOP_BTC: o_result = result_btc.result;
            default: ;
        endcase
    end
endmodule
