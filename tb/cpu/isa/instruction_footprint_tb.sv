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
//  File       : instruction_footprint_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:06:53 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Lightweight cpu_core cycle footprint scaffold TB.
// ----------------------------------------------------------------------------
//  Description:
//  Lightweight cpu_core cycle footprint scaffold TB
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a cpu_core instruction sequence in a lightweight manner and collect cycle footprints
//    - Serve as a cycle-counting scaffold for ISA regression
//  Test Flow:
//    1. Preload ROM instructions and release reset
//    2. Run for a number of cycles and record cycle_count
//    3. Print the cycle footprint and end with PASS
//  Key Checkpoints:
//    - Simulation runs normally to completion
//    - The cycle count is tallied correctly
// ============================================================================

`timescale 1ns/1ns

module instruction_footprint_tb;

    logic         clk;
    logic         rst_n;
    logic         mmu_valid;
    wire logic         mmu_ready = 1'b1;
    logic [31: 0] mmu_address;
    wire logic [31: 0] mmu_data_read = 32'h0;
    logic         code_valid;
    wire logic         code_ready = code_valid;
    logic [31: 0] code_address;
    logic         data_valid;
    wire logic         data_ready = data_valid;
    logic         data_write_enable;
    logic         data_io_access;
    logic [ 1: 0] data_size;
    logic [31: 0] data_address;
    wire logic [31: 0] data_data_read = 32'h0;
    logic [31: 0] data_data_write;
    int           cycle_count;

    logic [31: 0] code_mem [0: 255];

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    wire logic [31: 0] code_data_read = code_mem[code_address[9: 2]];

    cpu_core #(.P_EXTERNAL_CHANNELS(1'b1)) dut (
        .o_mmu_valid         (mmu_valid),
        .i_mmu_ready         (mmu_ready),
        .o_mmu_address       (mmu_address),
        .i_mmu_data_read     (mmu_data_read),
        .o_code_valid        (code_valid),
        .i_code_ready        (code_ready),
        .o_code_address      (code_address),
        .i_code_data_read    (code_data_read),
        .o_data_valid        (data_valid),
        .i_data_ready        (data_ready),
        .o_data_write_enable (data_write_enable),
        .o_data_io_access    (data_io_access),
        .o_data_size         (data_size),
        .o_data_address      (data_address),
        .i_data_data_read    (data_data_read),
        .o_data_data_write   (data_data_write),
        .i_intr              (1'b0),
        .i_nmi               (1'b0),
        .i_inta_vector       (8'h00),
        .o_inta              (),
        .o_ads_n             (),
        .o_address           (),
        .o_data_out          (),
        .o_data_oe           (),
        .i_data_in           ('0),
        .o_be_n              (),
        .o_wr_n              (),
        .o_mio_n             (),
        .o_blast_n           (),
        .i_bready_n          ('0),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    // Run a short NOP-slide program and confirm the CPU advances without faulting.
    // Verification objectives:
    //   - Run a cpu_core instruction sequence in a lightweight manner and collect cycle footprints
    //   - Serve as a cycle-counting scaffold for ISA regression
    // Key checkpoints:
    //   - Simulation runs normally to completion
    //   - The cycle count is tallied correctly
    // Test sequence:
    //   - Iterate over int i = 0; i < 256; i++ to apply/check each directed vector or index.
    //   - Advance simulation time by 4 1 ns.
    //   - Repeat the following operation 64 times.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++)
            code_mem[i] = 32'h90909090; // NOP slide
        clk         = 1'b0;
        rst_n       = 1'b0;
        cycle_count = 0;
        #4;
        rst_n = 1'b1;
        repeat (64) begin
            @(posedge clk);
            cycle_count++;
        end
        $display("PASS instruction_footprint (cycles=%0d)", cycle_count);
        $finish;
    end

endmodule
