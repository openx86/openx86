// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : isa_if.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: ISA-style CPU bus interface (common for
//  chipset UVM agents).
// ----------------------------------------------------------------------------
//  Description:
//  ISA-style CPU bus interface (common for chipset UVM agents)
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
    input  logic  clk, // Module clock
    input  logic  rst_n // Active-low reset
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
    logic         reset_request;
    logic [7: 0] irq_in;
    logic         irq_ack;
    logic         irq_out;
    logic [7: 0] irq_vector;

    clocking mon_cb @(posedge clk);
        default input #1step;
        input cs_n, rd_n, wr_n, addr, d_in, d_out;
    endclocking

    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Drive request_address from 16'd0.
    //   - Drive request_wdata from 8'd0.
    initial begin
        irq_in          = 8'h00;
        irq_ack         = 1'b0;
        request_valid   = 1'b0;
        reset_request   = 1'b0;
        request_read    = 1'b0;
        request_address = 16'd0;
        request_wdata   = 8'd0;
    end

    // Drive chip-select, read/write strobes, address, and write data from the request fields.
    // Sensitivity: negedge clk or negedge rst_n.
    // Operation:
    //   - On active-low reset (rst_n = 0), clear/initialize cs_n, rd_n, wr_n, addr, d_in.
    //   - Evaluate !rst_n and drive the corresponding conditional behavior.
    //   - Drive addr from 16'd0.
    //   - Drive d_in from 8'd0.
    //   - Drive rd_n from !(request_valid && request_read).
    //   - Drive wr_n from !(request_valid && !request_read).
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

    // Perform one complete ISA bus transfer and return the sampled read data.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals request_address, request_wdata, request_read, request_valid to their programmed values.
    //   - Advance to the next falling edge of the clock.
    task automatic transfer(input logic [15: 0] address,
                            input  logic        read_cycle,
                            input  logic [7: 0] write_data,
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
