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
//  Description : IS61WV102416 asynchronous SRAM functional and timing model
// ============================================================================

`ifndef OPENX86_IS61WV102416_MODEL
`define OPENX86_IS61WV102416_MODEL
// 10 ns speed grade (-10) limits from the IS61WV102416ALL datasheet:
// tWC=10, tSCE=8, tAW=8, tPWB=8, tPWE1=8, tPWE2=10, tSD=6 (all in ns).
// The -8 grade is selected by lowering the setup and pulse parameters.
module is61wv102416_model #(
    parameter bit   P_CHECK_TIMING      = 1'b1,
    parameter int   P_READ_DELAY_NS     = 0,
    parameter real  P_WRITE_CYCLE_NS    = 10.0,
    parameter real  P_CE_SETUP_NS       = 8.0,
    parameter real  P_BE_SETUP_NS       = 8.0,
    parameter real  P_ADDR_SETUP_NS     = 8.0,
    parameter real  P_WRITE_PULSE_NS    = 8.0,
    parameter real  P_WRITE_PULSE_OE_NS = 10.0,
    parameter real  P_DATA_SETUP_NS     = 6.0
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
    realtime prev_write_start [0:1];
    realtime address_change, ce_change;
    realtime be_change [0:1];
    realtime data_change [0:1];

    // Bus ownership is resolved explicitly by o_data_oe; the optional inertial
    // delay models tAA/tDOE read access time without internal tristates.
    assign #(P_READ_DELAY_NS) o_data = mem[i_addr];
    assign o_data_oe = {(!i_ce_n && !i_oe_n && i_we_n && !i_ub_n),
                        (!i_ce_n && !i_oe_n && i_we_n && !i_lb_n)};
    assign write_active = {!i_ce_n && !i_we_n && !i_ub_n,
                           !i_ce_n && !i_we_n && !i_lb_n};

    initial begin
        write_started       = 2'b00;
        write_start[0]      = -1000.0;
        write_start[1]      = -1000.0;
        prev_write_start[0] = -1000.0;
        prev_write_start[1] = -1000.0;
        address_change      = -1000.0;
        ce_change           = -1000.0;
        be_change[0]        = -1000.0;
        be_change[1]        = -1000.0;
        data_change[0]      = -1000.0;
        data_change[1]      = -1000.0;
    end
    always @(i_addr) address_change = $realtime;
    always @(negedge i_ce_n) ce_change = $realtime;
    always @(negedge i_lb_n) be_change[0] = $realtime;
    always @(negedge i_ub_n) be_change[1] = $realtime;
    always @(i_data[7: 0]) data_change[0] = $realtime;
    always @(i_data[15: 8]) data_change[1] = $realtime;
    for (genvar lane = 0; lane < 2; lane++) begin : g_write_lane
        always @(posedge write_active[lane]) begin
            prev_write_start[lane] = write_start[lane];
            write_start[lane] = $realtime;
            write_started[lane] = 1'b1;
        end
        // CE, WE, or this lane's byte enable can terminate the write.
        always @(negedge write_active[lane]) begin
            if (write_started[lane]) begin
                if (P_CHECK_TIMING) begin
                    if ($realtime - write_start[lane] <
                        (i_oe_n ? P_WRITE_PULSE_NS : P_WRITE_PULSE_OE_NS))
                        $fatal(1, "SRAM lane %0d write pulse is too short", lane);
                    if ($realtime - ce_change < P_CE_SETUP_NS)
                        $fatal(1, "SRAM CE setup to write end is too short");
                    if ($realtime - be_change[lane] < P_BE_SETUP_NS)
                        $fatal(1, "SRAM lane %0d byte enable setup is too short", lane);
                    if ($realtime - address_change < P_ADDR_SETUP_NS)
                        $fatal(1, "SRAM address setup to write end is too short");
                    if ($realtime - data_change[lane] < P_DATA_SETUP_NS)
                        $fatal(1, "SRAM lane %0d data setup to write end is too short", lane);
                    if (prev_write_start[lane] >= 0.0 &&
                        write_start[lane] - prev_write_start[lane] < P_WRITE_CYCLE_NS)
                        $fatal(1, "SRAM lane %0d write cycle time is too short", lane);
                end
                mem[i_addr][lane * 8 +: 8] = i_data[lane * 8 +: 8];
                write_started[lane] = 1'b0;
            end
        end
    end

endmodule
`endif
