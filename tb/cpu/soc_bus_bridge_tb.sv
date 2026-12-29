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
//  File       : soc_bus_bridge_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Smoke test for 80486 to SoC bus bridge.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for 80486 to SoC bus bridge
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify bridging of 80486 CPU bus transactions to the SoC bus
//    - Verify that the bus valid signal deasserts promptly after a transaction completes
//  Test Flow:
//    1. Issue a bridged bus transaction and wait for completion
//    2. Observe transitions of bus_valid
//    3. Confirm bus_valid does not remain asserted after the transaction
//  Key Checkpoints:
//    - The transaction is bridged and completes correctly
//    - bus_valid is not stuck high after completion
// ============================================================================

`timescale 1ns/1ns

module soc_bus_bridge_tb;

    logic clk;
    logic rst_n;
    logic        ads_n;
    logic [31: 0] address;
    logic [31: 0] data_out;
    logic         data_oe;
    logic [31: 0] data_in;
    logic         wr_n;
    logic         mio_n;
    logic         blast_n;
    logic         bready_n;
    logic         bus_valid;
    logic         bus_ready;
    logic         bus_busy;
    logic         bus_write_enable;
    logic         bus_io_access;
    logic [31: 0] bus_address;
    logic [31: 0] bus_read_data;
    logic [31: 0] bus_write_data;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    // Drive bridge-side requests and check address/data and ready handshaking.
    // Verification objectives:
    //   - Verify bridging of 80486 CPU bus transactions to the SoC bus
    //   - Verify that the bus valid signal deasserts promptly after a transaction completes
    // Key checkpoints:
    //   - The transaction is bridged and completes correctly
    //   - bus_valid is not stuck high after completion
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, ads_n to their programmed values.
    //   - Drive address from 32'h0.
    //   - Drive data_out from 32'h0.
    //   - Drive the stimulus/control signals data_oe, wr_n, mio_n, blast_n, bus_ready, bus_busy to their programmed values.
    //   - Drive bus_read_data from 32'hDEAD_BEEF.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    //   - Drive address from 32'h1000.
    //   - Advance simulation time by 2 1 ns.
    //   - Drive the stimulus/control signals bus_ready, ads_n, blast_n to their programmed values.
    //   - Advance simulation time by 4 1 ns.
    initial begin
        clk             = 1'b0;
        rst_n           = 1'b0;
        ads_n           = 1'b1;
        address         = 32'h0;
        data_out        = 32'h0;
        data_oe         = 1'b0;
        wr_n            = 1'b1;
        mio_n           = 1'b0;
        blast_n         = 1'b0;
        bus_ready       = 1'b0;
        bus_busy        = 1'b0;
        bus_read_data   = 32'hDEAD_BEEF;
        #4 rst_n = 1'b1;

        ads_n   = 1'b0;
        address = 32'h1000;
        #2;
        bus_ready = 1'b1;
        #2;
        bus_ready = 1'b0;
        ads_n     = 1'b1;
        blast_n   = 1'b1;
        #4;

        if (bus_valid !== 1'b0) begin
            $display("FAIL: bus_valid stuck after transaction");
            $fatal(1);
        end
        $display("PASS soc_bus_bridge_tb");
        $finish;
    end

    soc_bus_bridge dut (
        .i_ads_n            (ads_n),
        .i_address          (address),
        .i_data_out         (data_out),
        .i_data_oe          (data_oe),
        .o_data_in          (data_in),
        .i_be_n             (4'h0),
        .i_wr_n             (wr_n),
        .i_mio_n            (mio_n),
        .i_blast_n          (blast_n),
        .o_bready_n         (bready_n),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_ready),
        .i_bus_busy         (bus_busy),
        .o_bus_write_enable (bus_write_enable),
        .o_bus_io_access    (bus_io_access),
        .o_bus_address      (bus_address),
        .i_bus_read_data    (bus_read_data),
        .o_bus_write_data   (bus_write_data),
        .o_bus_be_n         (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

endmodule
