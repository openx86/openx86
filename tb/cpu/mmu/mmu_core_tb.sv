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
//  File       : mmu_core_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: MMU flat segmentation and paging integration smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  MMU flat segmentation and paging integration smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify MMU address translation in flat segmentation and paging modes
//    - Verify correct segment/page exception flags
//  Test Flow:
//    1. Issue flat-mode translations via do_translate and check physical addresses
//    2. Switch to paging mode and translate again
//    3. Check segment-fault and page-fault flags
//  Key Checkpoints:
//    - Flat translation has no segment fault
//    - Paged translation has no exception and the physical address is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module mmu_core_tb;

    logic         clk;
    logic         rst_n;
    logic         valid;
    logic         ready;
    logic         protected_mode;
    logic [ 5: 0][15: 0] segment_selector;
    logic [ 5: 0][63: 0] segment_descriptor;
    logic [ 1: 0] cpl;
    logic [ 2: 0] segment_index;
    logic [31: 0] effective_address;
    logic         write_enable;
    logic         paging_enable;
    logic [31: 0] page_directory_base;
    logic [31: 0] physical_address;
    logic         segment_fault;
    logic         segment_not_present;
    logic         stack_segment_fault;
    logic         page_fault;
    logic         fault_present;
    logic [31: 0] fault_linear_address;
    logic         bus_valid;
    logic         bus_ready;
    logic         bus_we;
    logic [31: 0] bus_addr;
    logic [31: 0] bus_rdata;
    logic [31: 0] bus_wdata;

    logic [31: 0] mem [0: 4095];
    logic         bus_ready_r;
    int           pass_count;

    localparam logic [63: 0] LP_FLAT_CODE_DESC = 64'h0000_FFFF_00CF_9A00;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    assign bus_rdata = mem[bus_addr >> 2];

    // Concurrent sequential logic driving bus_ready_r for the verification environment.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            bus_ready_r <= 1'b0;
        end else begin
            bus_ready_r <= bus_valid;
        end
    end

    assign bus_ready = bus_ready_r;

    mmu_core dut (
        .i_valid                   (valid),
        .o_ready                   (ready),
        .i_protected_mode          (protected_mode),
        .i_segment_selector        (segment_selector),
        .i_segment_descriptor      (segment_descriptor),
        .i_current_privilege_level (cpl),
        .i_segment_index           (segment_index),
        .i_effective_address       (effective_address),
        .i_write_enable            (write_enable),
        .i_paging_enable           (paging_enable),
        .i_page_directory_base     (page_directory_base),
        .i_virtual_8086_mode       (1'b0),
        .i_tlb_invall              (1'b0),
        .i_tlb_invlpg              (1'b0),
        .i_tlb_invlpg_linear       (32'h0),
        .o_physical_address        (physical_address),
        .o_segment_fault           (segment_fault),
        .o_segment_not_present     (segment_not_present),
        .o_stack_segment_fault     (stack_segment_fault),
        .o_page_fault              (page_fault),
        .o_fault_present           (fault_present),
        .o_fault_linear_address    (fault_linear_address),
        .o_bus_valid               (bus_valid),
        .i_bus_ready               (bus_ready),
        .o_bus_write_enable        (bus_we),
        .o_bus_address             (bus_addr),
        .i_bus_data_read           (bus_rdata),
        .o_bus_data_write          (bus_wdata),
        .clk                       (clk),
        .rst_n                     (rst_n)
    );

    // Drive one translation request and wait for the MMU to assert ready.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Loop while ~ready holds, stepping through the operation until completion.
    task automatic do_translate(
        input  logic [31: 0] ea,
        input  logic         paging_on
    );
        begin
            effective_address   = ea;
            paging_enable       = paging_on;
            valid               = 1'b0;
            @(posedge clk);
            valid               = 1'b1;

            // While block: Repeat the loop body while ~ready holds, advancing state each iteration until it fails.
            while (~ready) @(posedge clk);
            valid               = 1'b0;
            @(posedge clk);
        end
    endtask

    // Set up page tables and segment descriptors, then verify flat and paged translations.
    // Verification objectives:
    //   - Verify MMU address translation in flat segmentation and paging modes
    //   - Verify correct segment/page exception flags
    // Key checkpoints:
    //   - Flat translation has no segment fault
    //   - Paged translation has no exception and the physical address is correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, protected_mode to their programmed values.
    //   - Drive cpl from 2'b00.
    //   - Drive segment_index from `index_reg_seg__CS.
    //   - Drive page_directory_base from 32'h0.
    //   - Drive segment_selector from '{default: 16'h0}.
    //   - Drive segment_descriptor from '{default: 64'h0}.
    //   - Drive segment_selector[`index_reg_seg__CS] from 16'h0008.
    //   - Drive mem[32'h0 >> 2] from 32'h0000_2003.
    //   - Drive mem[32'h2000 >> 2] from 32'h0000_0007.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        protected_mode = 1'b1;
        cpl = 2'b00;
        segment_index = `index_reg_seg__CS;
        write_enable = 1'b0;
        paging_enable = 1'b0;
        page_directory_base = 32'h0;
        segment_selector = '{default: 16'h0};
        segment_descriptor = '{default: 64'h0};
        segment_selector[`index_reg_seg__CS] = 16'h0008;
        segment_descriptor[`index_reg_seg__CS] = LP_FLAT_CODE_DESC;
        mem[32'h0 >> 2] = 32'h0000_2003;
        mem[32'h2000 >> 2] = 32'h0000_0007;
        pass_count = 0;
        #8 rst_n = 1'b1;
        @(posedge clk);

        do_translate(32'h0000_0100, 1'b0);
        if ((~segment_fault) && (physical_address == 32'h0000_0100)) begin
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL mmu_core_tb flat translate pa=%08h sf=%b",
                     physical_address, segment_fault);
            $finish(1);
        end

        do_translate(32'h0000_0200, 1'b1);
        if ((~segment_fault) && (~page_fault) && (physical_address == 32'h0000_0200)) begin
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL mmu_core_tb paging translate pa=%08h pf=%b sf=%b",
                     physical_address, page_fault, segment_fault);
            $finish(1);
        end

        if (pass_count == 2) begin
            $display("PASS mmu_core_tb flat+paging");
        end
        $finish;
    end

endmodule
