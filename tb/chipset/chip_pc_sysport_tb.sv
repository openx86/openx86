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
//  File       : chip_pc_sysport_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_pc_sysport that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_pc_sysport_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify read/write and bit semantics of PC system port registers
//    - Verify port readback and control bit behavior
//  Test Flow:
//    1. Read and write each system port via wr/rd
//    2. Compare readback values using check/check_eq
//    3. Count failures and report a conclusion
//  Key Checkpoints:
//    - Port readback values match expectations
//    - Failure count is zero
// ============================================================================

// ============================================================================
// chip_pc_sysport testbench: 0x92 A20/fast reset, 0x61 Port B speaker/refresh
// ============================================================================
`timescale 1ns/1ps
module chip_pc_sysport_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic        valid;
    logic        we;
    logic [15: 0] addr;
    logic [ 7: 0] wdata;
    logic [ 7: 0] rdata;
    logic        pit_out2;
    logic        a20_en;
    logic        fast_reset;
    logic        speaker;

    logic hit_sysport;
    logic cs_n;
    logic wr_n;
    logic rd_n;

    assign hit_sysport = (addr == 16'h0061) || (addr == 16'h0092);
    assign cs_n = !(valid && hit_sysport);
    assign wr_n = !(valid && we && hit_sysport);
    assign rd_n = !(valid && !we && hit_sysport);

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_pc_sysport dut (
        .clk          ( clk ),
        .rst_n        ( rst_n ),
        .i_cs_n       ( cs_n ),
        .i_rd_n       ( rd_n ),
        .i_wr_n       ( wr_n ),
        .i_addr       ( addr ),
        .i_d          ( wdata ),
        .o_d          ( rdata ),
        .i_pit_out2   ( pit_out2 ),
        .o_a20_en     ( a20_en ),
        .o_fast_reset ( fast_reset ),
        .o_speaker    ( speaker )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Verification task wr: drive a write transfer on the bus/interface.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr, wdata to their programmed values.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(negedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(negedge clk);
        valid = 0;
    endtask

    // Drive a single I/O read cycle and capture the returned data byte.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr to their programmed values.
    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(negedge clk);
        valid = 1;
        we    = 0;
        addr  = a;
        #1;
        d     = rdata;
        @(negedge clk);
        valid = 0;
    endtask

    // Record a pass or fail for a boolean condition with a labeled message.
    // Operation:
    //   - Check !cond; raise a failure if the condition is violated.
    //   - Report a diagnostic error/warning for a failed expectation (FAIL: %s).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check(input logic cond, input string msg);
        if (!cond) begin
            fail_cnt++;
            $error("FAIL: %s", msg);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // Compare an 8-bit readback against an expected value and report the result.
    // Operation:
    //   - Check got !== exp; raise a failure if the condition is violated.
    //   - Report a diagnostic error/warning for a failed expectation (FAIL: %s got=%h exp=%h).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check_eq(input logic [ 7: 0] got, input logic [ 7: 0] exp, input string msg);
        if (got !== exp) begin
            fail_cnt++;
            $error("FAIL: %s got=%h exp=%h", msg, got, exp);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify read/write and bit semantics of PC system port registers
    //   - Verify port readback and control bit behavior
    // Key checkpoints:
    //   - Port readback values match expectations
    //   - Failure count is zero
    // Test sequence:
    //   - Drive the stimulus/control signals rst_n, valid, we to their programmed values.
    //   - Drive addr from 16'h0000.
    //   - Drive wdata from 8'h00.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke check to record a pass or fail for a boolean condition with a labeled message.
    //   - Invoke rd to drive a single I/O read cycle and capture the returned data byte.
    //   - Invoke check_eq to compare an 8-bit readback against an expected value and report the result.
    //   - Invoke wr to drive a write transfer on the bus/interface.
    //   - Drive o_speaker from T2 OUT & bit1 pit_out2 = 1'b1.
    initial begin : main_test
        logic [ 7: 0] v;
        logic [ 7: 0] v1;
        clk = 1'b0;
        rst_n    = 0;
        valid    = 0;
        we       = 0;
        addr     = 16'h0000;
        wdata    = 8'h00;
        pit_out2 = 0;
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // reset default: A20 enabled, fast reset inactive
        check(a20_en === 1'b1, "reset: A20 enabled");
        check(fast_reset === 1'b0, "reset: fast_reset inactive");
        rd(16'h0092, v);
        check_eq(v, 8'h02, "reset: read 0x92 = 0x02");

        // 0x92 bit1 disables A20 -> decode gate input goes to 0
        wr(16'h0092, 8'h00);
        check(a20_en === 1'b0, "0x92 bit1=0: A20 disabled");
        rd(16'h0092, v);
        check_eq(v, 8'h00, "0x92 readback after disable");

        // fast reset is a latched level and can be written 1 or 0
        wr(16'h0092, 8'h02);
        check(a20_en === 1'b1, "0x92 bit1=1: A20 re-enabled");
        wr(16'h0092, 8'h03);
        check(fast_reset === 1'b1, "0x92 bit0=1: fast_reset asserted");
        rd(16'h0092, v);
        check_eq(v, 8'h03, "0x92 readback fast_reset=1");
        wr(16'h0092, 8'h02);
        check(fast_reset === 1'b0, "0x92 bit0=0: fast_reset deasserted");

        // only bits 1:0 are writable (QEMU behavior); high-bit writes are ignored
        wr(16'h0092, 8'hFE);
        rd(16'h0092, v);
        check_eq(v, 8'h02, "0x92 upper bits ignored");
        check(a20_en === 1'b1, "0x92 0xFE keeps A20 enabled");

        // 0x61: write-latch readback (bits 4/5 are synthesized)
        wr(16'h0061, 8'h03);
        rd(16'h0061, v);
        check_eq({4'h0, v[ 3: 0]}, 8'h03, "0x61 latch bits3:0 readback");
        // bit4 refresh toggles on each read: two consecutive reads are always opposite (phase-independent)
        rd(16'h0061, v);
        rd(16'h0061, v1);
        check(v1[4] !== v[4], "0x61 refresh bit4 alternates on consecutive reads");
        rd(16'h0061, v);
        check(v[4] !== v1[4], "0x61 refresh bit4 keeps flipping");

        // bit5 reads back PIT T2 OUT; o_speaker = T2 OUT & bit1
        pit_out2 = 1'b1;
        rd(16'h0061, v);
        check(v[5] === 1'b1, "0x61 bit5 reflects T2 OUT");
        check(speaker === 1'b1, "speaker on: T2 OUT=1 bit1=1");
        pit_out2 = 1'b0;
        #1;
        check(speaker === 1'b0, "speaker off: T2 OUT=0");
        wr(16'h0061, 8'h01);
        pit_out2 = 1'b1;
        #1;
        check(speaker === 1'b0, "speaker off: bit1=0 gate closed");

        // Unmatched port (0x62, no chip select) read returns 0xFF
        rd(16'h0062, v);
        check_eq(v, 8'hFF, "non-decoded port returns 0xFF");

        // Cross all port writes with both timer output levels.
        for (int data = 0; data < 256; data++)
            for (int timer = 0; timer < 2; timer++) begin
                @(negedge clk);
                pit_out2 = 1'(timer);
                wr(16'h0092, 8'(data));
                @(negedge clk);
                if ({a20_en, fast_reset} !== 2'((data & 3)))
                    $fatal(1, "Port 92 data=%h outputs=%b%b", 8'(data), a20_en, fast_reset);
                wr(16'h0061, 8'(data));
                @(negedge clk);
                if (speaker !== (1'(timer) && 1'(data >> 1)))
                    $fatal(1, "Port 61 data=%h timer=%0d speaker=%b", 8'(data), timer, speaker);
                rd(16'h0061, v);
                if ((v & 8'hCF) !== ((8'(data) & 8'hCF)) || v[5] !== 1'(timer))
                    $fatal(1, "Port 61 data=%h timer=%0d read=%h", 8'(data), timer, v);
            end
        if (fail_cnt != 0)
            $fatal(1, "chip_pc_sysport_tb FAIL: %0d checks failed", fail_cnt);
        $display("PASS chip_pc_sysport_tb");
        $finish;
    end

endmodule
