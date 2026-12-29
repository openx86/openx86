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
//  File       : mmu_bus_arbiter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:10 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify ownership of outstanding page-table reads.
// ----------------------------------------------------------------------------
//  Description:
//  Exercises IFU priority at idle, non-preemptive LSU requests, delayed
//  completion, simultaneous requests and reset during an outstanding read.
// ============================================================================

`timescale 1ns/1ps

module mmu_bus_arbiter_tb;
    logic         clk;
    logic         rst_n;
    logic         ifu_valid;
    logic         ifu_ready;
    logic [31: 0] ifu_address;
    logic         lsu_valid;
    logic         lsu_ready;
    logic [31: 0] lsu_address;
    logic         mmu_valid;
    logic         mmu_ready;
    logic [31: 0] mmu_address;

    mmu_bus_arbiter dut (
        .i_ifu_valid   (ifu_valid),
        .o_ifu_ready   (ifu_ready),
        .i_ifu_address (ifu_address),
        .i_lsu_valid   (lsu_valid),
        .o_lsu_ready   (lsu_ready),
        .i_lsu_address (lsu_address),
        .o_mmu_valid   (mmu_valid),
        .i_mmu_ready   (mmu_ready),
        .o_mmu_address (mmu_address),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n       = 1'b0;
        ifu_valid   = 1'b0;
        ifu_address = 32'h0000_1000;
        lsu_valid   = 1'b0;
        lsu_address = 32'h0000_2000;
        mmu_ready   = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        lsu_valid = 1'b1;
        #1;
        if (!mmu_valid || mmu_address !== lsu_address)
            $fatal(1, "FAIL: LSU initial request");

        @(negedge clk);
        ifu_valid = 1'b1;
        repeat (3) begin
            #1;
            if (!mmu_valid || mmu_address !== lsu_address || ifu_ready || lsu_ready)
                $fatal(1, "FAIL: outstanding LSU request was preempted");
            @(negedge clk);
        end
        mmu_ready = 1'b1;
        #1;
        if (!lsu_ready || ifu_ready || mmu_address !== lsu_address)
            $fatal(1, "FAIL: LSU response routed to wrong owner");
        @(negedge clk);
        mmu_ready = 1'b0;
        lsu_valid = 1'b0;
        #1;
        if (!mmu_valid || mmu_address !== ifu_address)
            $fatal(1, "FAIL: IFU request after LSU response");

        @(negedge clk);
        lsu_valid = 1'b1;
        mmu_ready = 1'b1;
        #1;
        if (!ifu_ready || lsu_ready || mmu_address !== ifu_address)
            $fatal(1, "FAIL: IFU priority or response");
        @(negedge clk);
        mmu_ready = 1'b0;
        ifu_valid = 1'b0;
        lsu_valid = 1'b0;
        #1;
        if (mmu_valid || ifu_ready || lsu_ready)
            $fatal(1, "FAIL: idle");

        lsu_valid = 1'b1;
        @(negedge clk);
        rst_n = 1'b0;
        lsu_valid = 1'b0;
        #1;
        if (mmu_valid || ifu_ready || lsu_ready)
            $fatal(1, "FAIL: reset did not release bus");
        @(negedge clk);
        rst_n = 1'b1;
        ifu_valid = 1'b1;
        lsu_valid = 1'b1;
        mmu_ready = 1'b1;
        #1;
        if (!ifu_ready || lsu_ready || mmu_address !== ifu_address)
            $fatal(1, "FAIL: immediate response priority after reset");
        $display("mmu_bus_arbiter_tb PASS");
        $finish;
    end
endmodule
