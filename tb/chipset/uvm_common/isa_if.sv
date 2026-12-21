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
//  File        : isa_if.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ISA-style CPU bus interface (common for chipset UVM agents)
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: ISA-style CPU bus interface (common for
//  chipset UVM agents).
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Define the signal interface between ISA bus and the UVM verification platform
//    - Encapsulate bus transfer tasks for direct use by the driver and tests
//  Test Flow:
//    1. Declare clock, reset, and address/data/control interface signals
//    2. Drive and sample the bus in transfer/read_window tasks per the chip protocol
//  Key Checkpoints:
//    - Interface signals map one-to-one to the ISA bus ports
//    - Timing tasks satisfy the setup/hold requirements of the bus protocol
// ============================================================================

interface isa_if (
    input logic clk,
    input logic rst_n
);

    logic         cs_n;
    logic         rd_n;
    logic         wr_n;
    logic [15: 0] addr;
    logic [ 7: 0] d_in;
    logic [ 7: 0] d_out;
    logic         request_valid;
    logic         request_read;
    logic [15: 0] request_address;
    logic [ 7: 0] request_wdata;

    clocking mon_cb @(posedge clk);
        default input #1step;
        input cs_n, rd_n, wr_n, addr, d_in, d_out;
    endclocking

    initial begin
        request_valid   = 1'b0;
        request_read    = 1'b0;
        request_address = 16'd0;
        request_wdata   = 8'd0;
    end

    // Functional block: Drive chip-select, read/write strobes, address, and write data from the request fields.
    always_ff @(negedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cs_n <= 1'b1;
            rd_n <= 1'b1;
            wr_n <= 1'b1;
            addr <= 16'd0;
            d_in <= 8'd0;
        end else begin
            cs_n <= !request_valid;
            rd_n <= !(request_valid && request_read);
            wr_n <= !(request_valid && !request_read);
            addr <= request_address;
            d_in <= request_wdata;
        end
    end

    // Functional block: Perform one complete ISA bus transfer and return the sampled read data.
    task automatic transfer(input logic [15: 0] address,
                            input logic read_cycle,
                            input logic [ 7: 0] write_data,
                            output logic [ 7: 0] read_data);
        @(posedge clk);
        request_address = address;
        request_wdata   = write_data;
        request_read    = read_cycle;
        request_valid   = 1'b1;
        @(negedge clk);
        @(posedge clk);
        read_data     = d_out;
        request_valid = 1'b0;
    endtask

endinterface
