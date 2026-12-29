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
//  File       : paging_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: paging_unit PTE/PDE attribute and page fault smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  paging_unit PTE/PDE attribute and page fault smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify PDE/PTE attribute decoding and legal translation in the paging unit
//    - Verify page faults, CR2 latching, and write-protection exceptions
//  Test Flow:
//    1. Apply page tables and linear addresses via do_translate
//    2. Check physical addresses for legal translations
//    3. Verify not-present, CR2, and write-protection faults
//  Key Checkpoints:
//    - Legal translation returns the correct physical address with no fault
//    - Fault flags and CR2 are correct on page/write-protection faults
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module paging_unit_tb;

    logic         clk;
    logic         rst_n;
    logic         valid;
    logic         ready;
    logic [31: 0] linear_address;
    logic [31: 0] page_dir_base;
    logic [ 1: 0] cpl;
    logic         is_write;
    logic [31: 0] physical_address;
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
    int           pass_count;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    paging_unit dut (
        .i_valid                (valid),
        .o_ready                (ready),
        .i_linear_address       (linear_address),
        .i_page_directory_base  (page_dir_base),
        .i_cpl                  (cpl),
        .i_is_write             (is_write),
        .i_tlb_invall           (1'b0),
        .i_tlb_invlpg           (1'b0),
        .i_tlb_invlpg_linear    (32'h0),
        .o_physical_address     (physical_address),
        .o_page_fault           (page_fault),
        .o_fault_present        (fault_present),
        .o_fault_linear_address (fault_linear_address),
        .o_bus_valid            (bus_valid),
        .i_bus_ready            (bus_ready),
        .o_bus_write_enable     (bus_we),
        .o_bus_address          (bus_addr),
        .i_bus_data_read        (bus_rdata),
        .o_bus_data_write       (bus_wdata),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    logic         bus_ready_r;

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

    // Drive one linear-address translation and wait for the paging unit to complete.
    // Operation:
    //   - Drive the stimulus/control signals is_write, cpl, valid to their programmed values.
    //   - Advance to the next rising edge of the clock.
    //   - Loop while ~ready holds, stepping through the operation until completion.
    task automatic do_translate(
        input  logic [31: 0] lin,
        input  logic         write_en,
        input  logic [1: 0]  req_cpl
    );
        begin
            linear_address  = lin;
            is_write        = write_en;
            cpl             = req_cpl;
            valid           = 1'b0;
            @(posedge clk);
            valid           = 1'b1;

            // While block: Repeat the loop body while ~ready holds, advancing state each iteration until it fails.
            while (~ready) @(posedge clk);
            valid           = 1'b0;
            @(posedge clk);
        end
    endtask

    // Set up PDE/PTE entries and verify translations, permissions, and fault flags.
    // Verification objectives:
    //   - Verify PDE/PTE attribute decoding and legal translation in the paging unit
    //   - Verify page faults, CR2 latching, and write-protection exceptions
    // Key checkpoints:
    //   - Legal translation returns the correct physical address with no fault
    //   - Fault flags and CR2 are correct on page/write-protection faults
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, valid to their programmed values.
    //   - Drive linear_address from 32'h0.
    //   - Drive page_dir_base from 32'h0000.
    //   - Drive cpl from 2'b00.
    //   - Drive mem[32'h0 >> 2] from 32'h0000_2003.
    //   - Drive mem[32'h2000 >> 2] from 32'h0000_3007.
    //   - Drive mem[32'h2004 >> 2] from 32'h0000_0000.
    //   - Drive mem[32'h3000 >> 2] from 32'h0000_0000.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    //   - Advance simulation time by 2 1 ns.
    initial begin
        clk               = 1'b0;
        rst_n             = 1'b0;
        valid             = 1'b0;
        linear_address    = 32'h0;
        page_dir_base     = 32'h0000;
        cpl               = 2'b00;
        is_write          = 1'b0;
        pass_count        = 0;

        mem[32'h0 >> 2]     = 32'h0000_2003;
        mem[32'h2000 >> 2]  = 32'h0000_3007;
        mem[32'h2004 >> 2]  = 32'h0000_0000;
        mem[32'h3000 >> 2]  = 32'h0000_0000;

        #4 rst_n = 1'b1;
        #2;

        do_translate(32'h0000_0123, 1'b0, 2'b00);
        if (page_fault || (physical_address != 32'h0000_3123)) begin
            $fatal(1, "FAIL valid translation phys=%h fault=%b", physical_address, page_fault);
        end
        pass_count++;

        do_translate(32'h0000_1000, 1'b0, 2'b00);
        if (!page_fault || fault_present) begin
            $fatal(1, "FAIL not-present PTE fault=%b present=%b", page_fault, fault_present);
        end
        if (fault_linear_address != 32'h0000_1000) begin
            $fatal(1, "FAIL CR2 linear addr=%h", fault_linear_address);
        end
        pass_count++;

        // Use a different page so TLB hit from the first translate cannot skip the WP check
        mem[32'h2004 >> 2] = 32'h0000_4001;
        do_translate(32'h0000_1789, 1'b1, 2'b00);
        if (!page_fault || !fault_present) begin
            $fatal(1, "FAIL write-protection fault=%b present=%b", page_fault, fault_present);
        end
        pass_count++;

        $display("PASS paging_unit_tb pass_count=%0d", pass_count);
        $finish;
    end

endmodule
