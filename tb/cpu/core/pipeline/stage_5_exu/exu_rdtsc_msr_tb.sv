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
//  File       : exu_rdtsc_msr_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the TSC register and MSR selector. Verifies free-running
//  time-stamp counter increment behavior and RDMSR/WRMSR storage for TSC,
//  SYSENTER registers, PAT and MTRR capability/default-type registers.
// ----------------------------------------------------------------------------
//  Description:
//  RDTSC counter and MSR file coverage testbench
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify free-running increment behavior of the RDTSC time-stamp counter
//    - Verify RDMSR/WRMSR of TSC, SYSENTER, PAT, and MTRR registers
//  Test Flow:
//    1. Read the TSC after reset and verify it increments
//    2. Perform write/read round-trips of SYSENTER MSRs
//    3. Verify read/write values of MTRRCAP/PAT and the TSC MSR
//  Key Checkpoints:
//    - The TSC increments monotonically
//    - All MSR readback values are correct
// ============================================================================

`timescale 1ns/1ns

`include "tb/cpu/core/pipeline/stage_5_exu/units/msr_test_fixture.svh"

module exu_rdtsc_msr_tb;

    logic         clk;
    logic         rst_n;
    logic         tsc_en;
    logic         msr_address_valid;
    logic         pmc_valid;
    logic [63: 0] pmc_data;
    logic [63: 0] tsc;
    logic         msr_valid;
    logic         msr_write;
    logic [31: 0] msr_addr;
    logic [31: 0] msr_eax_in;
    logic [31: 0] msr_edx_in;
    logic [31: 0] msr_eax_out;
    logic [31: 0] msr_edx_out;
    logic [31: 0] sysenter_cs;
    logic [31: 0] sysenter_esp;
    logic [31: 0] sysenter_eip;

    rf_x86_tsc u_rdtsc (
        .i_enable     (tsc_en),
        .i_write      (msr_valid && msr_write && (msr_addr == 32'h0000_0010)),
        .i_write_data ({msr_edx_in, msr_eax_in}),
        .o_tsc        (tsc),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    msr_test_fixture u_msr (
        .i_valid         (msr_valid),
        .i_write         (msr_write),
        .i_address       (msr_addr),
        .i_eax           (msr_eax_in),
        .i_edx           (msr_edx_in),
        .i_tsc           (tsc),
        .i_pmc_user      (1'b0),
        .o_pmc_valid     (pmc_valid),
        .o_pmc_data      (pmc_data),
        .o_address_valid (msr_address_valid),
        .o_eax           (msr_eax_out),
        .o_edx           (msr_edx_out),
        .o_sysenter_cs   (sysenter_cs),
        .o_sysenter_esp  (sysenter_esp),
        .o_sysenter_eip  (sysenter_eip),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // Verify TSC advancement and MSR read/write behavior.
    // Verification objectives:
    //   - Verify free-running increment behavior of the RDTSC time-stamp counter
    //   - Verify RDMSR/WRMSR of TSC, SYSENTER, PAT, and MTRR registers
    // Key checkpoints:
    //   - The TSC increments monotonically
    //   - All MSR readback values are correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, tsc_en, msr_valid, msr_write to their programmed values.
    //   - Drive msr_addr from 32'h0.
    //   - Drive msr_eax_in from 32'h0.
    //   - Drive msr_edx_in from 32'h0.
    //   - Advance simulation time by 12 1 ns.
    //   - Wait for 5 posedge clk events before proceeding.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive msr_addr from 32'h0000_0174.
    initial begin
        clk         = 1'b0;
        rst_n       = 1'b0;
        tsc_en      = 1'b0;
        msr_valid   = 1'b0;
        msr_write   = 1'b0;
        msr_addr    = 32'h0;
        msr_eax_in  = 32'h0;
        msr_edx_in  = 32'h0;
        #12;
        rst_n  = 1'b1;
        tsc_en = 1'b1;
        repeat (5) @(posedge clk);
        #1;
        if (tsc < 64'd4) begin
            $display("FAIL TSC did not advance: %0d", tsc);
            $finish(1);
        end

        msr_valid  = 1'b1;
        msr_write  = 1'b1;
        msr_addr   = 32'h0000_0174;
        msr_eax_in = 32'h0000_0010;
        msr_edx_in = 32'h0;
        @(posedge clk);
        #1;
        msr_addr   = 32'h0000_0175;
        msr_eax_in = 32'h0000_8000;
        @(posedge clk);
        #1;
        msr_addr   = 32'h0000_0176;
        msr_eax_in = 32'h0000_9000;
        @(posedge clk);
        #1;
        msr_valid = 1'b0;

        // If block: Guard the following operations with sysenter_cs !== 32'h0000_0010 || sysenter_esp !== 32'h0000_8000 || sysenter_eip !== 32'h0000_9000.
        if (sysenter_cs !== 32'h0000_0010 || sysenter_esp !== 32'h0000_8000 ||
            sysenter_eip !== 32'h0000_9000) begin
            $display("FAIL SYSENTER MSRs: %h %h %h", sysenter_cs, sysenter_esp, sysenter_eip);
            $finish(1);
        end

        msr_addr = 32'h0000_00FE;
        #1;
        if (msr_eax_out !== 32'h0000_0508) begin
            $display("FAIL MTRRCAP: %h", msr_eax_out);
            $finish(1);
        end
        msr_addr = 32'h0000_0277;
        #1;
        if (msr_eax_out !== 32'h0007_0406 || msr_edx_out !== 32'h0007_0406) begin
            $display("FAIL PAT: %h %h", msr_edx_out, msr_eax_out);
            $finish(1);
        end
        msr_addr = 32'h0000_0010;
        #1;
        if ({msr_edx_out, msr_eax_out} !== tsc) begin
            $display("FAIL MSR TSC read: %h vs %h", {msr_edx_out, msr_eax_out}, tsc);
            $finish(1);
        end
        msr_valid  = 1'b1;
        msr_write  = 1'b1;
        msr_eax_in = 32'h1234_5678;
        msr_edx_in = 32'h0000_0001;
        @(posedge clk);
        #1;
        msr_valid = 1'b0;
        if (tsc !== 64'h0000_0001_1234_5678 || !msr_address_valid) begin
            $display("FAIL TSC write: %h", tsc);
            $finish(1);
        end
        msr_addr = 32'h0000_00FE;
        #1;
        if (msr_address_valid) begin
            $display("FAIL MTRRCAP writable");
            $finish(1);
        end
        msr_write = 1'b0;
        msr_addr  = 32'hffff_ffff;
        #1;
        if (msr_address_valid) begin
            $display("FAIL unknown MSR accepted");
            $finish(1);
        end
        msr_addr   = 32'h0000_00C1;
        msr_valid  = 1'b1;
        msr_write  = 1'b1;
        msr_eax_in = 32'd0;
        msr_edx_in = 32'd0;
        @(posedge clk);
        #1;
        msr_addr   = 32'h0000_0186;
        msr_eax_in = 32'h0042_0079;
        @(posedge clk);
        #1;
        msr_valid = 1'b0;
        repeat (4) @(posedge clk);
        #1;
        msr_addr = 32'd0;
        #1;
        if (!pmc_valid || pmc_data < 64'd4) begin
            $display("FAIL PMC clock count: %h", pmc_data);
            $finish(1);
        end
        msr_addr = 32'd2;
        #1;
        if (pmc_valid) begin
            $display("FAIL invalid PMC index");
            $finish(1);
        end
        $display("PASS exu_rdtsc_msr_tb");
        $finish;
    end

endmodule
