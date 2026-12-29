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
//  File       : tss_privilege_stack_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: tss_privilege_stack ESP/SS field fetch smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  tss_privilege_stack ESP/SS field fetch smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify extraction of ESP/SS fields from the TSS
//    - Verify loading of stack pointer/segment selector required for privilege switches
//  Test Flow:
//    1. Preload TSS data and trigger field reads
//    2. Observe ESP/SS outputs
//    3. Compare against expected field values
//  Key Checkpoints:
//    - ESP/SS fields are extracted correctly
//    - No field extraction errors
// ============================================================================

`timescale 1ns/1ns

module tss_privilege_stack_tb;

    logic         clk;
    logic         rst_n;
    logic         start;
    logic [31: 0] tss_base;
    logic [ 1: 0] target_cpl;
    logic         busy;
    logic         done;
    logic [31: 0] new_esp;
    logic [15: 0] new_ss;
    logic         bus_valid;
    logic         bus_ready;
    logic         bus_we;
    logic [31: 0] bus_addr;
    logic [31: 0] bus_rdata;
    logic [31: 0] bus_wdata;
    logic [31: 0] mem [0: 255];
    logic         bus_ready_r;
    int           pass_count;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    assign bus_rdata = mem[bus_addr[9: 2]];
    assign bus_ready = bus_ready_r;

    // Concurrent sequential logic driving bus_ready_r for the verification environment.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n)
            bus_ready_r <= 1'b0;
        else
            bus_ready_r <= bus_valid;
    end

    tss_privilege_stack dut (
        .i_start            (start),
        .i_tss_base         (tss_base),
        .i_target_cpl       (target_cpl),
        .o_busy             (busy),
        .o_done             (done),
        .o_new_esp          (new_esp),
        .o_new_ss           (new_ss),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_ready),
        .o_bus_write_enable (bus_we),
        .o_bus_address      (bus_addr),
        .i_bus_data_read    (bus_rdata),
        .o_bus_data_write   (bus_wdata),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // Verify TSS ESP/SS selection and readback for each target privilege level.
    // Verification objectives:
    //   - Verify extraction of ESP/SS fields from the TSS
    //   - Verify loading of stack pointer/segment selector required for privilege switches
    // Key checkpoints:
    //   - ESP/SS fields are extracted correctly
    //   - No field extraction errors
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, start to their programmed values.
    //   - Drive tss_base from 32'h0000_0100.
    //   - Drive target_cpl from 2'd0.
    //   - Iterate over int i = 0; i < 256; i++ to apply/check each directed vector or index.
    //   - Drive mem[(32'h104) >> 2] from 32'h0000_AAAA.
    //   - Drive mem[(32'h108) >> 2] from 32'h0000_0018.
    //   - Drive mem[(32'h10C) >> 2] from 32'h0000_BBBB.
    //   - Drive mem[(32'h110) >> 2] from 32'h0000_0020.
    //   - Advance simulation time by 4 1 ns.
    //   - Advance to the next rising edge of the clock.
    initial begin
        clk         = 1'b0;
        rst_n       = 1'b0;
        start       = 1'b0;
        tss_base    = 32'h0000_0100;
        target_cpl  = 2'd0;
        pass_count  = 0;

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++)
            mem[i] = 32'h0;
        mem[(32'h104) >> 2] = 32'h0000_AAAA;
        mem[(32'h108) >> 2] = 32'h0000_0018;
        mem[(32'h10C) >> 2] = 32'h0000_BBBB;
        mem[(32'h110) >> 2] = 32'h0000_0020;
        #4;
        rst_n = 1'b1;
        @(posedge clk);

        start = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait (done);
        if ((new_esp == 32'h0000_AAAA) && (new_ss == 16'h0018))
            pass_count++;

        target_cpl = 2'd1;
        @(posedge clk);
        start = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait (done);
        if ((new_esp == 32'h0000_BBBB) && (new_ss == 16'h0020))
            pass_count++;

        if (pass_count == 2)
            $display("PASS tss_privilege_stack");
        else
            $fatal(1, "FAIL tss_privilege_stack");
        $finish;
    end

endmodule
