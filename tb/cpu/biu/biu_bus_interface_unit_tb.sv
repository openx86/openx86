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
//  File       : biu_bus_interface_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify the uncached-access and MMU BIU arbitration contract.
// ----------------------------------------------------------------------------
//  Description:
//  Drives simultaneous requests and delayed external responses. Checks
//  priority, latched bus fields, response ownership, single-cycle ready
//  pulses and immediate service of the other requester after completion.
// ============================================================================

`timescale 1ns/1ps

module biu_bus_interface_unit_tb;
    logic         clk;
    logic         rst_n;
    logic         mmu_valid;
    logic         mmu_ready;
    logic [31: 0] mmu_address;
    logic [31: 0] mmu_rdata;
    logic         access_valid;
    logic         access_ready;
    logic         access_write;
    logic         access_io;
    logic [ 1: 0] access_size;
    logic [31: 0] access_address;
    logic [31: 0] access_wdata;
    logic [31: 0] access_rdata;
    logic         bus_valid;
    logic         bus_ready;
    logic         bus_write;
    logic         bus_io;
    logic [ 1: 0] bus_size;
    logic [31: 0] bus_address;
    logic [31: 0] bus_rdata;
    logic [31: 0] bus_wdata;

    biu_bus_interface_unit dut (
        .i_mmu_valid        (mmu_valid),
        .o_mmu_ready        (mmu_ready),
        .i_mmu_address      (mmu_address),
        .o_mmu_data_read    (mmu_rdata),
        .i_access_valid     (access_valid),
        .o_access_ready     (access_ready),
        .i_access_write     (access_write),
        .i_access_io        (access_io),
        .i_access_size      (access_size),
        .i_access_address   (access_address),
        .i_access_wdata     (access_wdata),
        .o_access_rdata     (access_rdata),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_ready),
        .o_bus_write_enable (bus_write),
        .o_bus_io_access    (bus_io),
        .o_bus_size         (bus_size),
        .o_bus_address      (bus_address),
        .i_bus_data_read    (bus_rdata),
        .o_bus_data_write   (bus_wdata),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n          = 1'b0;
        mmu_valid      = 1'b0;
        mmu_address    = 32'h1000;
        access_valid   = 1'b0;
        access_write   = 1'b1;
        access_io      = 1'b1;
        access_size    = 2'b01;
        access_address = 32'h1F0;
        access_wdata   = 32'h0000_BEEF;
        bus_ready      = 1'b0;
        bus_rdata      = 32'h0;
        repeat (2) @(negedge clk);
        rst_n        = 1'b1;
        mmu_valid    = 1'b1;
        access_valid = 1'b1;
        @(negedge clk);
        if (!bus_valid || bus_address !== 32'h1000 || bus_write || bus_io || bus_size !== 2'b10)
            $fatal(1, "FAIL: MMU arbitration priority");

        repeat (3) begin
            @(negedge clk);
            if (!bus_valid || bus_address !== 32'h1000 || mmu_ready || access_ready)
                $fatal(1, "FAIL: MMU transaction backpressure");
        end
        bus_rdata = 32'h1234_5678;
        bus_ready = 1'b1;
        @(negedge clk);
        if (!mmu_ready || access_ready || bus_valid || mmu_rdata !== 32'h1234_5678)
            $fatal(1, "FAIL: MMU completion");

        // Keep the completed requester asserted until its ready is sampled.
        // The other master can be selected in this very cycle.
        bus_ready = 1'b0;
        bus_rdata = 32'hFFFF_FFFF;
        @(negedge clk);
        mmu_valid = 1'b0;
        if (!bus_valid || bus_address !== 32'h1F0 || !bus_write || !bus_io ||
            bus_size !== 2'b01 || bus_wdata !== 32'hBEEF || mmu_ready)
            $fatal(1, "FAIL: access could not use MMU acknowledgement cycle");
        if (mmu_rdata !== 32'h1234_5678)
            $fatal(1, "FAIL: MMU response was not latched");

        // A later high-priority request must not interrupt an active access.
        mmu_address = 32'h2000;
        mmu_valid   = 1'b1;
        repeat (2) begin
            @(negedge clk);
            if (!bus_valid || bus_address !== 32'h1F0 || mmu_ready || access_ready)
                $fatal(1, "FAIL: access preempted");
        end
        bus_ready = 1'b1;
        bus_rdata = 32'hFACE_CAFE;
        @(negedge clk);
        if (!access_ready || mmu_ready || bus_valid || access_rdata !== 32'hFACE_CAFE)
            $fatal(1, "FAIL: access completion");
        bus_ready = 1'b0;
        @(negedge clk);
        access_valid = 1'b0;
        if (!bus_valid || bus_address !== 32'h2000 || access_ready)
            $fatal(1, "FAIL: pending MMU request");

        bus_ready = 1'b1;
        bus_rdata = 32'h9876_5432;
        @(negedge clk);
        if (!mmu_ready || bus_valid || mmu_rdata !== 32'h9876_5432)
            $fatal(1, "FAIL: second MMU completion");
        bus_ready = 1'b0;
        @(negedge clk);
        mmu_valid = 1'b0;
        if (bus_valid || mmu_ready || access_ready)
            $fatal(1, "FAIL: completed request repeated");
        $display("biu_bus_interface_unit_tb PASS");
        $finish;
    end
endmodule
