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
//  File   : exu_stack_call.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CALL execution unit computing the return address push and target branch
//  displacement for near and far calls.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_immediate,
//  i_displacement, i_has_imm, i_has_disp and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = new_esp; o_result.cf =
//  1'b0; o_result.pf = 1'b0; o_result.af = 1'b0; o_result.zf = 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_stack_call (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_immediate,
    input  logic        [31: 0] i_displacement,
    input  logic                i_has_imm,
    input  logic                i_has_disp,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [31: 0] return_addr;
    logic [31: 0] new_esp;
    logic [31: 0] stack_delta;

    // 16-bit opsize (real mode / 66-prefix): near CALL pushes a 16-bit IP.
    assign stack_delta = exu_stack_slot_bytes(i_mem_size);
    // Return address: prefer explicit imm (insn_eip+len from dec_to_uop);
    // fall back to src1 for legacy/indirect forms.
    assign return_addr = exu_select_src2(i_has_imm, i_immediate, i_src1_data);
    assign new_esp     = i_src2_data - stack_delta;

    assign o_result.result           = new_esp;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b1;
    assign o_result.mem_write_enable = 1'b1;
    assign o_result.mem_address      = new_esp;
    assign o_result.mem_write_data   = return_addr;

endmodule
