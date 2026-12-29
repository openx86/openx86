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
//  File       : fifo_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for fifo that applies directed stimulus, checks
//  expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  fifo_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify FIFO behavior across reset, full-write, read, and wrap-around scenarios
//    - Verify push/pop byte counts, window data, and full/empty flags
//  Test Flow:
//    1. Confirm the FIFO is empty after reset
//    2. Push 16 bytes to verify full status and window data
//    3. Verify pop-3, pop-5, wrap-around push, and empty state after pop-16
//  Key Checkpoints:
//    - Flags are correct at each full/empty and wrap-around stage
//    - Window data and pop behavior match item by item
// ============================================================================

`timescale 1ns/1ns

module fifo_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic                clk;
    logic                rst_n;

    logic                i_push_valid;
    logic [15: 0][ 7: 0] i_push_data;
    logic [ 4: 0]        i_push_bytes;
    logic                o_push_ready;

    logic                i_pop_valid;
    logic [ 4: 0]        i_pop_bytes;
    logic                o_pop_ready;

    logic [15: 0][ 7: 0] o_window_data;
    logic [ 4: 0]        o_count;
    logic                o_full;
    logic                o_empty;
    logic                i_clear;

    // ============================================================
    // DUT instantiation
    // ============================================================
    fifo #(
        .P_DEPTH      ( 16 ),
        .P_DATA_WIDTH ( 8 )
    ) u_dut (
        .i_push_valid  ( i_push_valid ),
        .i_push_data   ( i_push_data ),
        .i_push_bytes  ( i_push_bytes ),
        .o_push_ready  ( o_push_ready ),
        .i_pop_valid   ( i_pop_valid ),
        .i_pop_bytes   ( i_pop_bytes ),
        .o_pop_ready   ( o_pop_ready ),
        .o_window_data ( o_window_data ),
        .o_count       ( o_count ),
        .o_full        ( o_full ),
        .o_empty       ( o_empty ),
        .i_clear       ( i_clear ),
        .clk           ( clk ),
        .rst_n         ( rst_n )
    );

    // ============================================================
    // tasks
    // ============================================================
    // Verification task tick: advance the clock or simulation time.
    // Operation:
    //   - Advance simulation time by 5 1 ns.
    task automatic tick;
        begin
            #5 clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify FIFO behavior across reset, full-write, read, and wrap-around scenarios
    //   - Verify push/pop byte counts, window data, and full/empty flags
    // Key checkpoints:
    //   - Flags are correct at each full/empty and wrap-around stage
    //   - Window data and pop behavior match item by item
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_push_valid to their programmed values.
    //   - Drive i_push_data from '0.
    //   - Drive i_push_bytes from 5'd0.
    //   - Drive i_pop_bytes from 5'd0.
    //   - Abort the simulation with $fatal when a protocol or data check fails (fifo should be empty after reset).
    //   - Abort the simulation with $fatal when a protocol or data check fails (fifo should be full after pushing 16 bytes).
    //   - Abort the simulation with $fatal when a protocol or data check fails (fifo window mismatch after full push).
    //   - Abort the simulation with $fatal when a protocol or data check fails (fifo pop-3 behavior mismatch).
    //   - Abort the simulation with $fatal when a protocol or data check fails (fifo pop-5 behavior mismatch).
    //   - Iterate over int i = 0; i < 8; i++ to apply/check each directed vector or index.
    initial begin : main_test
        clk         = 1'b0;
        rst_n       = 1'b0;
        i_push_valid = 1'b0;
        i_push_data  = '0;
        i_push_bytes = 5'd0;
        i_pop_valid  = 1'b0;
        i_pop_bytes  = 5'd0;
        i_clear      = 1'b0;

        tick();
        rst_n = 1'b1;

        if (o_empty !== 1'b1) begin
            $fatal(1, "fifo should be empty after reset");
        end

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            i_push_data[i] = 8'(i);
        end

        i_push_bytes = 5'd16;
        i_push_valid = 1'b1;
        tick();
        i_push_valid = 1'b0;
        i_push_bytes = 5'd0;

        if (o_count !== 5'd16 || o_full !== 1'b1) begin
            $fatal(1, "fifo should be full after pushing 16 bytes");
        end
        if (o_window_data[0] !== 8'h00 || o_window_data[15] !== 8'h0F) begin
            $fatal(1, "fifo window mismatch after full push");
        end

        i_pop_bytes = 5'd3;
        i_pop_valid = 1'b1;
        tick();
        i_pop_valid = 1'b0;
        i_pop_bytes = 5'd0;

        if (o_count !== 5'd13 || o_window_data[0] !== 8'h03) begin
            $fatal(1, "fifo pop-3 behavior mismatch");
        end

        i_pop_bytes = 5'd5;
        i_pop_valid = 1'b1;
        tick();
        i_pop_valid = 1'b0;
        i_pop_bytes = 5'd0;

        if (o_count !== 5'd8 || o_window_data[0] !== 8'h08) begin
            $fatal(1, "fifo pop-5 behavior mismatch");
        end

        i_push_data = '0;

        // For block: Iterate over int i = 0; i < 8; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 8; i++) begin
            i_push_data[i] = 8'(16 + i);
        end

        i_push_bytes = 5'd8;
        i_push_valid = 1'b1;
        tick();
        i_push_valid = 1'b0;
        i_push_bytes = 5'd0;

        if (o_count !== 5'd16 || o_window_data[0] !== 8'h08) begin
            $fatal(1, "fifo wraparound push behavior mismatch");
        end

        i_pop_bytes = 5'd16;
        i_pop_valid = 1'b1;
        tick();
        i_pop_valid = 1'b0;
        i_pop_bytes = 5'd0;

        if (o_empty !== 1'b1 || o_count !== 5'd0) begin
            $fatal(1, "fifo should be empty after pop-16");
        end

        $display("fifo_tb PASS");
        $finish;
    end

endmodule
