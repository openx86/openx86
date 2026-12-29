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
//  File       : biu_burst_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Verify each BIU I/O request issues one bus read.
// ----------------------------------------------------------------------------
//  Description:
//  Verify each BIU I/O request issues one bus read
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify that each BIU I/O request issues exactly one bus read
//    - Verify I/O address decoding and readback data correctness
//  Test Flow:
//    1. Issue an I/O read request via read_port
//    2. Monitor the bus address and read count
//    3. Check the address and read count for the first and repeated requests
//  Key Checkpoints:
//    - The I/O address points to the expected 0x60
//    - Each request triggers exactly one bus read with no timeout
// ============================================================================

`timescale 1ns/1ns

module biu_burst_controller_tb;

    logic         clk;
    logic         rst_n;
    logic         req_valid;
    logic         req_ready;
    logic [31: 0] req_rdata;
    logic         ads_n;
    logic [31: 0] address;
    logic [31: 0] data_out;
    logic [31: 0] data_in;
    logic [ 3: 0] be_n;
    logic         wr_n;
    logic         mio_n;
    logic         blast_n;
    logic         bready_n;
    logic         bus_valid;
    logic [31: 0] bus_address;
    logic [31: 0] bus_data;
    int unsigned  bus_reads;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;
    assign bus_data = 32'h0000_005A + bus_reads;

    // Concurrent sequential monitor updating bus_reads and checking for protocol/data violations.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - On active-low reset (rst_n = 0), clear/initialize bus_reads.
    //   - Otherwise, when bus_valid, update the monitored state and enforce the check.
    //   - Evaluate !rst_n and drive the corresponding conditional behavior.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL unexpected I/O address %08h).
    //   - Drive bus_reads from bus_reads + 1.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bus_reads <= 0;
        end else if (bus_valid) begin
            if (bus_address != 32'h0000_0060)
                $fatal(1, "FAIL unexpected I/O address %08h", bus_address);
            bus_reads <= bus_reads + 1;
        end
    end

    biu_burst_controller dut (
        .i_req_valid     (req_valid),
        .o_req_ready     (req_ready),
        .i_req_write     (1'b0),
        .i_req_io        (1'b1),
        .i_req_code      (1'b0),
        .i_req_size      (2'b00),
        .i_req_address   (32'h0000_0060),
        .i_req_wdata     (32'h0),
        .o_req_rdata     (req_rdata),
        .o_req_beat_addr (),
        .o_ads_n         (ads_n),
        .o_address       (address),
        .o_data_out      (data_out),
        .o_data_oe       (),
        .i_data_in       (data_in),
        .o_be_n          (be_n),
        .o_wr_n          (wr_n),
        .o_dc_n          (),
        .o_mio_n         (mio_n),
        .o_blast_n       (blast_n),
        .i_bready_n      (bready_n),
        .i_hold          (1'b0),
        .o_hlda          (),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    soc_bus_bridge u_bridge (
        .i_ads_n            (ads_n),
        .i_address          (address),
        .i_data_out         (data_out),
        .i_data_oe          (1'b0),
        .o_data_in          (data_in),
        .i_be_n             (be_n),
        .i_wr_n             (wr_n),
        .i_mio_n            (mio_n),
        .i_blast_n          (blast_n),
        .o_bready_n         (bready_n),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_valid),
        .i_bus_busy         (1'b0),
        .o_bus_write_enable (),
        .o_bus_io_access    (),
        .o_bus_address      (bus_address),
        .i_bus_read_data    (bus_data),
        .o_bus_write_data   (),
        .o_bus_be_n         (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // Issue an I/O read request and verify the returned data or fail on timeout.
    // Operation:
    //   - Repeat the following operation 32 times.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL I/O read returned %08h, expected %08h).
    //   - Advance to the next falling edge of the clock.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL I/O read timed out).
    task automatic read_port(input logic [31: 0] expected);
        req_valid = 1'b1;
        repeat (32) begin
            @(negedge clk);
            if (req_ready) begin
                if (req_rdata !== expected)
                    $fatal(1, "FAIL I/O read returned %08h, expected %08h", req_rdata, expected);
                // The requester keeps valid asserted through the ready edge.
                @(posedge clk);
                @(negedge clk);
                req_valid = 1'b0;
                return;
            end
        end
        $fatal(1, "FAIL I/O read timed out");
    endtask

    // Verify repeated I/O reads reuse the address phase without extra bus cycles.
    // Verification objectives:
    //   - Verify that each BIU I/O request issues exactly one bus read
    //   - Verify I/O address decoding and readback data correctness
    // Key checkpoints:
    //   - The I/O address points to the expected 0x60
    //   - Each request triggers exactly one bus read with no timeout
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, req_valid to their programmed values.
    //   - Wait for 2 negedge clk events before proceeding.
    //   - Invoke read_port to issue an I/O read request and verify the returned data or fail on timeout.
    //   - Wait for 12 negedge clk events before proceeding.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL first I/O request issued %0d bus reads).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL repeated I/O address issued %0d bus reads).
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin
        clk       = 1'b0;
        rst_n     = 1'b0;
        req_valid = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        read_port(32'h0000_005A);
        repeat (12) @(negedge clk);
        if (bus_reads != 1)
            $fatal(1, "FAIL first I/O request issued %0d bus reads", bus_reads);
        read_port(32'h0000_005B);
        repeat (12) @(negedge clk);
        if (bus_reads != 2)
            $fatal(1, "FAIL repeated I/O address issued %0d bus reads", bus_reads);
        $display("PASS biu_burst_controller_tb");
        $finish;
    end

endmodule
