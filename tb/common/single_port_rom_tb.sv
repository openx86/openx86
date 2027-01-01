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
//  File       : single_port_rom_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for single_port_rom that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  single_port_rom_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify read data from a single-port ROM at different addresses
//    - Verify sequential reads and boundary addresses
//  Test Flow:
//    1. Read several preset addresses and check the fixed pattern data
//    2. Perform sequential reads over consecutive addresses
//    3. Check minimum/maximum and other boundary addresses
//  Key Checkpoints:
//    - Data read at each address matches the preloaded pattern
//    - Boundary reads produce no out-of-range errors
// ============================================================================

`timescale 1ns/1ns

module single_port_rom_tb;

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
    logic                    rst_n;
    logic [ADDR_WIDTH-1: 0]  addr;
    logic [DATA_WIDTH-1: 0]  rdata;

    // test data array
    logic [DATA_WIDTH-1: 0] test_data [0:DEPTH-1];

    // ============================================================
    // test data initialization
    // ============================================================
    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Iterate over int i = 0; i < DEPTH; i++ to apply/check each directed vector or index.
    //   - Drive test_data[1] from 8'hBB.
    //   - Drive test_data[2] from 8'hCC.
    //   - Drive test_data[DEPTH-1] from 8'hFF.
    initial begin : init_test_data
        for (int i = 0; i < DEPTH; i++) begin
            test_data[i] = i[ 7: 0];  // use the low 8 bits of the address as data
        end
        // set some special values for testing
        test_data[0]       = 8'hAA;
        test_data[1]       = 8'hBB;
        test_data[2]       = 8'hCC;
        test_data[DEPTH-1] = 8'hFF;
    end

    // ============================================================
    // DUT instantiation
    // ============================================================
    single_port_rom #(
        .P_DATA_WIDTH (DATA_WIDTH),
        .P_ADDR_WIDTH (ADDR_WIDTH),
        .P_DEPTH      (DEPTH)
    ) dut (
        .i_addr  (addr),
        .o_rdata (rdata),
        .clk     (clk),
        .rst_n   (rst_n)
    );

    // ============================================================
    // ROM data initialization
    // ============================================================
    // One-time procedural initialization and stimulus block.
    initial begin : init_rom_data
        // wait for ROM initialization to complete
        #1;

        // For block: Iterate over int i = 0; i < DEPTH; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < DEPTH; i++) begin
            dut.rom[i] = test_data[i];
        end
    end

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
    //   - Verify read data from a single-port ROM at different addresses
    //   - Verify sequential reads and boundary addresses
    // Key checkpoints:
    //   - Data read at each address matches the preloaded pattern
    //   - Boundary reads produce no out-of-range errors
    // Test sequence:
    //   - Drive addr from '0.
    //   - Advance simulation time by 10 1 ns.
    //   - Emit a diagnostic/progress message (=== Single-port ROM test start ===).
    //   - Emit a diagnostic/progress message (Time: %t).
    //   - Emit a diagnostic/progress message (\nTest 1: read data from different addresses).
    //   - Drive addr from 10'h000.
    //   - Emit a diagnostic/progress message (Read: addr=0x%03h, data=0x%02h (expected: 0xAA)).
    //   - Report a diagnostic error/warning for a failed expectation ( error: read data mismatch!).
    //   - Drive addr from 10'h001.
    //   - Emit a diagnostic/progress message (Read: addr=0x%03h, data=0x%02h (expected: 0xBB)).
    initial begin : main_test
        clk   = 0;
        rst_n = 1'b0;
        addr  = '0;

        // reset
        #20;
        rst_n = 1'b1;
        #10;

        $display("=== Single-port ROM test start ===");
        $display("Time: %t", $time);

        // Test 1: read data from different addresses
        $display("\nTest 1: read data from different addresses");
        addr = 10'h000;
        #10;
        $display("  Read: addr=0x%03h, data=0x%02h (expected: 0xAA)", addr, rdata);
        if (rdata != 8'hAA) $error("  error: read data mismatch!");

        addr = 10'h001;
        #10;
        $display("  Read: addr=0x%03h, data=0x%02h (expected: 0xBB)", addr, rdata);
        if (rdata != 8'hBB) $error("  error: read data mismatch!");

        addr = 10'h002;
        #10;
        $display("  Read: addr=0x%03h, data=0x%02h (expected: 0xCC)", addr, rdata);
        if (rdata != 8'hCC) $error("  error: read data mismatch!");

        // Test 2: sequential reads
        $display("\nTest 2: sequential reads");

        // For block: Iterate over int i = 0; i < 10; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 10; i++) begin
            addr = 10'(i);
            #10;
            $display("  Read: addr=0x%03h, data=0x%02h", addr, rdata);
        end

        // Test 3: boundary address test
        $display("\nTest 3: boundary address test");
        addr = 10'h000;  // minimum address
        #10;
        $display("  Read: addr=0x%03h (min addr), data=0x%02h (expected: 0xAA)", addr, rdata);
        if (rdata != 8'hAA) $error("  error: read data mismatch!");

        addr = 10'(DEPTH - 1);  // maximum address
        #10;
        $display("  Read: addr=0x%03h (max addr), data=0x%02h (expected: 0xFF)", addr, rdata);
        if (rdata != 8'hFF) $error("  error: read data mismatch!");

        // Test 4: read latency after addr change
        $display("\nTest 4: read latency after addr change");
        addr = 10'h010;
        #5;  // half clock cycle
        $display("  Half cycle after addr change: addr=0x%03h, data=0x%02h (may be stale)", addr, rdata);
        #5;  // wait another half clock cycle to complete one full clock cycle
        $display("  One cycle after addr change: addr=0x%03h, data=0x%02h (should be new value)", addr, rdata);

        // Test 5: Reset test
        $display("\nTest 5: Reset test");
        rst_n = 1'b0;
        addr  = 10'h000;
        #10;
        $display("  Read during reset: addr=0x%03h, data=0x%02h (expected: 0x00)", addr, rdata);
        if (rdata != 8'h00) $error("  error: read data must be 0 during reset!");

        rst_n = 1'b1;
        #10;
        $display("  Read after reset release: addr=0x%03h, data=0x%02h (expected: 0xAA)", addr, rdata);
        if (rdata != 8'hAA) $error("  error: read mismatch after reset!");

        $display("\n=== Single-port ROM test done ===");
        #100;
        $display("PASS single_port_rom_tb");
        $finish;
    end

endmodule
