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
//  File        : exu_sse_rf.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SSE XMM0-XMM7 register file and MXCSR storage
// ----------------------------------------------------------------------------
//  Module Overview:
//  SSE architectural register file holding XMM0-XMM7 (128 bits each) and the
//  32-bit MXCSR control/status register, with two combinational read ports and
//  one synchronous write port used by the SSE execution unit.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_sse_rf (
    input  logic         i_write_enable,
    input  logic [ 2: 0] i_write_index,
    input  logic [127: 0] i_write_data,
    input  logic         i_mxcsr_we,
    input  logic [31: 0] i_mxcsr_wdata,
    input  logic [ 2: 0] i_read_index_a,
    output logic [127: 0] o_read_data_a,
    input  logic [ 2: 0] i_read_index_b,
    output logic [127: 0] o_read_data_b,
    input  logic          i_restore,
    input  logic [1023: 0] i_restore_state,
    output logic [1023: 0] o_state,
    output logic [31: 0] o_mxcsr,
    input  logic         clk,
    input  logic         rst_n
);

    logic [127: 0] xmm_reg [0: 7];
    logic [ 31: 0] mxcsr_r;

    // Functional block: Write the addressed XMM register and MXCSR on reset or write enable.
    always_ff @(posedge clk or negedge rst_n) begin : ff_sse_rf
        if (~rst_n) begin
            for (int i = 0; i < 8; i++) begin
                xmm_reg[i] <= 128'h0;
            end
            mxcsr_r <= 32'h0000_1F80;
        end else begin
            if (i_restore) begin
                for (int i = 0; i < 8; i++)
                    xmm_reg[i] <= i_restore_state[i * 128 +: 128];
            end else if (i_write_enable)
                xmm_reg[i_write_index] <= i_write_data;
            if (i_mxcsr_we)
                mxcsr_r <= i_mxcsr_wdata;
        end
    end

    assign o_read_data_a = xmm_reg[i_read_index_a];
    assign o_read_data_b = xmm_reg[i_read_index_b];
    assign o_mxcsr       = mxcsr_r;
    for (genvar i = 0; i < 8; i++) begin : gen_state
        assign o_state[i * 128 +: 128] = xmm_reg[i];
    end

endmodule
