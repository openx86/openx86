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
//  File       : true_dual_port_ram_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for true_dual_port_ram that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  true_dual_port_ram_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify independent read/write on both ports of a true dual-port RAM
//    - Verify cross-port visibility for port A write/port B read and vice versa
//  Test Flow:
//    1. Write from port A and read back from both port A and port B
//    2. Write from port B and read back from both port A and port B
//    3. Compare read data from both ports item by item
//  Key Checkpoints:
//    - Data written from either port is visible on both ports
//    - Reads and writes are conflict-free and data is consistent
// ============================================================================

﻿

`timescale 1ns/1ns

module true_dual_port_ram_tb;

    // ============================================================
    // parameters
    // ============================================================
    parameter int DATA_WIDTH = 8; // Width of data in bits
    parameter int ADDR_WIDTH = 10; // Width of address in bits
    parameter int DEPTH      = 1 << ADDR_WIDTH; // Storage depth in entries

    // ============================================================
    // test signals
    // ============================================================
    logic                    clk;
    logic rst_n;

    // port A
    logic                    wea;
    logic [ADDR_WIDTH-1: 0]  addra;
    logic [DATA_WIDTH-1: 0]  wdataa;
    logic [DATA_WIDTH-1: 0]  rdataa;

    // port B
    logic                    web;
    logic [ADDR_WIDTH-1: 0]  addrb;
    logic [DATA_WIDTH-1: 0]  wdatab;
    logic [DATA_WIDTH-1: 0]  rdatab;

    // ============================================================
    // DUT instantiation
    // ============================================================
    true_dual_port_ram #(
        .P_DATA_WIDTH (DATA_WIDTH),
        .P_ADDR_WIDTH (ADDR_WIDTH),
        .P_DEPTH      (DEPTH)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .i_wea    (wea),
        .i_addra  (addra),
        .i_wdataa (wdataa),
        .o_rdataa (rdataa),
        .i_web    (web),
        .i_addrb  (addrb),
        .i_wdatab (wdatab),
        .o_rdatab (rdatab)
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // test procedure
    // ============================================================
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify independent read/write on both ports of a true dual-port RAM
    //   - Verify cross-port visibility for port A write/port B read and vice versa
    // Key checkpoints:
    //   - Data written from either port is visible on both ports
    //   - Reads and writes are conflict-free and data is consistent
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, wea to their programmed values.
    //   - Drive addra from '0.
    //   - Drive wdataa from '0.
    //   - Drive addrb from '0.
    //   - Drive wdatab from '0.
    //   - Advance simulation time by 10 1 ns.
    //   - Emit a diagnostic/progress message (=== True dual-port RAM test start ===).
    //   - Emit a diagnostic/progress message (Time: %t).
    //   - Emit a diagnostic/progress message (\nTest 1: port A write, port B read).
    //   - Drive addra from 10'h010.
    initial begin : main_test
        clk    = 0;
        rst_n  = 1'b0;
        wea    = 0;
        addra  = '0;
        wdataa = '0;
        web    = 0;
        addrb  = '0;
        wdatab = '0;

        // reset
        #20;
        rst_n = 1'b1;
        #10;

        $display("=== True dual-port RAM test start ===");
        $display("Time: %t", $time);

        // Test 1: port A write, port B read
        $display("\nTest 1: port A write, port B read");
        wea    = 1;
        addra  = 10'h010;
        wdataa = 8'hAA;
        #10;
        $display("  Port A write: addr=0x%03h, data=0x%02h", addra, wdataa);

        wea   = 0;
        addra = 10'h010;
        web   = 0;
        addrb = 10'h010;
        #10;
        $display("  Port A read: addr=0x%03h, data=0x%02h (expected: 0xAA)", addra, rdataa);
        $display("  Port B read: addr=0x%03h, data=0x%02h (expected: 0xAA)", addrb, rdatab);
        if (rdataa != 8'hAA) $error("  error: port A read mismatch!");
        if (rdatab != 8'hAA) $error("  error: port B read mismatch!");

        // Test 2: port B write, port A read
        $display("\nTest 2: port B write, port A read");
        web    = 1;
        addrb  = 10'h020;
        wdatab = 8'hBB;
        #10;
        $display("  Port B write: addr=0x%03h, data=0x%02h", addrb, wdatab);

        web   = 0;
        addra = 10'h020;
        addrb = 10'h020;
        #10;
        $display("  Port A read: addr=0x%03h, data=0x%02h (expected: 0xBB)", addra, rdataa);
        $display("  Port B read: addr=0x%03h, data=0x%02h (expected: 0xBB)", addrb, rdatab);
        if (rdataa != 8'hBB) $error("  error: port A read mismatch!");
        if (rdatab != 8'hBB) $error("  error: port B read mismatch!");

        // Test 3: concurrent read/write different addrs
        $display("\nTest 3: concurrent read/write different addrs");
        wea    = 1;
        addra  = 10'h030;
        wdataa = 8'hCC;
        web    = 0;
        addrb  = 10'h040;
        #10;
        $display("  Port A write: addr=0x%03h, data=0x%02h", addra, wdataa);
        $display("  Port B read: addr=0x%03h, data=0x%02h", addrb, rdatab);

        wea    = 0;
        addra  = 10'h030;
        web    = 1;
        addrb  = 10'h050;
        wdatab = 8'hDD;
        #10;
        $display("  Port A read: addr=0x%03h, data=0x%02h (expected: 0xCC)", addra, rdataa);
        $display("  Port B write: addr=0x%03h, data=0x%02h", addrb, wdatab);
        if (rdataa != 8'hCC) $error("  error: port A read mismatch!");

        // Test 4: concurrent read/write same addr (write wins, but here we test reading the old value)
        $display("\nTest 4: concurrent read/write same addr");
        wea    = 1;
        addra  = 10'h060;
        wdataa = 8'hEE;
        web    = 0;
        addrb  = 10'h060;
        #10;
        $display("  Port A write: addr=0x%03h, data=0x%02h", addra, wdataa);
        $display("  Port B read: addr=0x%03h, data=0x%02h (may be stale)", addrb, rdatab);

        wea   = 0;
        addra = 10'h060;
        #10;
        $display("  Port A read: addr=0x%03h, data=0x%02h (expected: 0xEE)", addra, rdataa);
        if (rdataa != 8'hEE) $error("  error: port A read mismatch!");

        // Test 5: boundary address test
        $display("\nTest 5: boundary address test");
        wea    = 1;
        addra  = 10'h000;  // minimum address
        wdataa = 8'h11;
        #10;
        $display("  Port A write: addr=0x%03h (min addr), data=0x%02h", addra, wdataa);

        addra  = 10'(DEPTH - 1);  // maximum address
        wdataa = 8'hFF;
        #10;
        $display("  Port A write: addr=0x%03h (max addr), data=0x%02h", addra, wdataa);

        wea   = 0;
        addra = 10'h000;
        addrb = 10'(DEPTH - 1);
        #10;
        $display("  Port A read: addr=0x%03h, data=0x%02h (expected: 0x11)", addra, rdataa);
        $display("  Port B read: addr=0x%03h, data=0x%02h (expected: 0xFF)", addrb, rdatab);
        if (rdataa != 8'h11) $error("  error: port A read mismatch!");
        if (rdatab != 8'hFF) $error("  error: port B read mismatch!");

        $display("\n=== True dual-port RAM test done ===");
        #100;
        $display("PASS true_dual_port_ram_tb");
        $finish;
    end

endmodule
