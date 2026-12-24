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
module is61wv102416_model #(
    parameter bit P_CHECK_TIMING = 1'b1
) (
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

    timeunit 1ns;
    timeprecision 1ps;
    logic [15: 0] mem [0:1048575];
    logic [ 1: 0] write_active;
    logic [ 1: 0] write_started;
    realtime write_start [0:1];
    realtime address_change, low_data_change, high_data_change;

    assign o_data = mem[i_addr];
    assign o_data_oe = {(!i_ce_n && !i_oe_n && i_we_n && !i_ub_n),
                        (!i_ce_n && !i_oe_n && i_we_n && !i_lb_n)};
    assign write_active = {!i_ce_n && !i_we_n && !i_ub_n,
                           !i_ce_n && !i_we_n && !i_lb_n};

    initial begin
        write_started = 2'b00;
        write_start[0] = 0.0;
        write_start[1] = 0.0;
        address_change = 0.0;
        low_data_change = 0.0;
        high_data_change = 0.0;
    end
    always @(i_addr) address_change = $realtime;
    always @(i_data[7: 0]) low_data_change = $realtime;
    always @(i_data[15: 8]) high_data_change = $realtime;
    for (genvar lane = 0; lane < 2; lane++) begin : g_write_lane
        always @(posedge write_active[lane]) begin
            write_start[lane] = $realtime;
            write_started[lane] = 1'b1;
        end
        // CE, WE, or this lane's byte enable can terminate the write.
        always @(negedge write_active[lane]) begin
            if (write_started[lane]) begin
                if (P_CHECK_TIMING && ($realtime - write_start[lane] < (i_oe_n ? 8.0 : 10.0)))
                    $fatal(1, "SRAM lane %0d write pulse is too short", lane);
                if (P_CHECK_TIMING && ($realtime - address_change < 8.0))
                    $fatal(1, "SRAM address setup to write end is too short");
                if (P_CHECK_TIMING && ($realtime - (lane == 0 ? low_data_change : high_data_change) < 6.0))
                    $fatal(1, "SRAM lane %0d data setup to write end is too short", lane);
                mem[i_addr][lane * 8 +: 8] = i_data[lane * 8 +: 8];
                write_started[lane] = 1'b0;
            end
        end
    end

endmodule
`endif
