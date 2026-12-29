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
//  File       : tlb_simple_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: tlb_simple lookup / fill / INVLPG / invall smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  tlb_simple lookup / fill / INVLPG / invall smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify TLB lookup, fill, and invalidation behavior
//    - Verify INVLPG and invalidate-all operations
//  Test Flow:
//    1. Insert entries and perform lookup hit tests
//    2. Verify miss fill and entry update
//    3. Perform INVLPG and invall and check entry invalidation
//  Key Checkpoints:
//    - Hit/miss and fill results are correct
//    - Entries no longer hit after invalidation
// ============================================================================

`timescale 1ns/1ns

module tlb_simple_tb;

    logic         clk;
    logic         rst_n;
    logic         lookup_valid;
    logic [31: 0] lookup_linear;
    logic         hit;
    logic         hit_rw;
    logic         hit_us;
    logic [31: 0] phys_page;
    logic         fill_valid;
    logic [31: 0] fill_linear;
    logic [31: 0] fill_phys;
    logic         invall;
    logic         invlpg;
    logic [31: 0] invlpg_linear;
    int           pass_count;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    tlb_simple dut (
        .i_lookup_valid   (lookup_valid),
        .i_lookup_linear  (lookup_linear),
        .o_hit            (hit),
        .o_hit_rw         (hit_rw),
        .o_hit_us         (hit_us),
        .o_phys_page_base (phys_page),
        .i_fill_valid     (fill_valid),
        .i_fill_linear    (fill_linear),
        .i_fill_phys_page (fill_phys),
        .i_fill_rw        (1'b0),
        .i_fill_us        (1'b0),
        .i_invall         (invall),
        .i_invlpg         (invlpg),
        .i_invlpg_linear  (invlpg_linear),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    // Verify TLB fill, lookup hit/miss, single-page invalidate, and invalidate-all.
    // Verification objectives:
    //   - Verify TLB lookup, fill, and invalidation behavior
    //   - Verify INVLPG and invalidate-all operations
    // Key checkpoints:
    //   - Hit/miss and fill results are correct
    //   - Entries no longer hit after invalidation
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, lookup_valid to their programmed values.
    //   - Drive lookup_linear from 32'h0.
    //   - Drive fill_linear from 32'h0.
    //   - Drive fill_phys from 32'h0.
    //   - Drive invlpg_linear from 32'h0.
    //   - Advance simulation time by 4 1 ns.
    //   - Advance to the next rising edge of the clock.
    //   - Drive fill_linear from 32'h0001_2000.
    //   - Drive fill_phys from 32'h00AB_C000.
    //   - Drive lookup_linear from 32'h0001_2345.
    initial begin
        clk            = 1'b0;
        rst_n          = 1'b0;
        lookup_valid   = 1'b0;
        lookup_linear  = 32'h0;
        fill_valid     = 1'b0;
        fill_linear    = 32'h0;
        fill_phys      = 32'h0;
        invall         = 1'b0;
        invlpg         = 1'b0;
        invlpg_linear  = 32'h0;
        pass_count     = 0;
        #4;
        rst_n = 1'b1;
        @(posedge clk);

        fill_linear  = 32'h0001_2000;
        fill_phys    = 32'h00AB_C000;
        fill_valid   = 1'b1;
        @(posedge clk);
        fill_valid = 1'b0;

        lookup_linear = 32'h0001_2345;
        lookup_valid  = 1'b1;
        #1;
        if (hit && (phys_page == 32'h00AB_C000))
            pass_count++;
        lookup_valid = 1'b0;
        @(posedge clk);

        invlpg_linear = 32'h0001_2000;
        invlpg        = 1'b1;
        @(posedge clk);
        invlpg = 1'b0;
        lookup_valid = 1'b1;
        #1;
        if (~hit)
            pass_count++;
        lookup_valid = 1'b0;

        fill_linear = 32'h0002_0000;
        fill_phys   = 32'h0011_1000;
        fill_valid  = 1'b1;
        @(posedge clk);
        fill_valid = 1'b0;
        invall = 1'b1;
        @(posedge clk);
        invall = 1'b0;
        lookup_linear = 32'h0002_0100;
        lookup_valid  = 1'b1;
        #1;
        if (~hit)
            pass_count++;

        if (pass_count == 3)
            $display("PASS tlb_simple");
        else
            $fatal(1, "FAIL tlb_simple pass_count=%0d", pass_count);
        $finish;
    end

endmodule
