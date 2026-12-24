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
//  File        : is61wv102416_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Functional asynchronous SRAM model with byte enables
// ============================================================================

`ifndef OPENX86_IS61WV102416_MODEL
`define OPENX86_IS61WV102416_MODEL
module is61wv102416_model (
    input  logic [19: 0] i_addr,
    input  logic [15: 0] i_data,
    input  logic         i_ce_n,
    input  logic         i_oe_n,
    input  logic         i_we_n,
    input  logic         i_lb_n,
    input  logic         i_ub_n,
    output logic [15: 0] o_data,
    output logic [ 1: 0] o_data_oe,
    input  logic         clk,
    input  logic         rst_n
);

    logic [15: 0] mem [0:1048575];

    assign o_data = mem[i_addr];
    assign o_data_oe = {(!i_ce_n && !i_oe_n && i_we_n && !i_ub_n),
                        (!i_ce_n && !i_oe_n && i_we_n && !i_lb_n)};

    // A write cycle ends on the first rising edge of WE or CE.
    always @(posedge i_we_n or posedge i_ce_n) begin
        if ((!i_we_n || !i_ce_n) && (!i_lb_n || !i_ub_n)) begin
            if (!i_lb_n)
                mem[i_addr][7: 0] = i_data[7: 0];
            if (!i_ub_n)
                mem[i_addr][15: 8] = i_data[15: 8];
        end
    end

endmodule
`endif
