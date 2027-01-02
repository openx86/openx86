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
//  File       : isa_raw_hazard_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:06:53 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: ISA regression for back-to-back RAW dependency correctness.
// ----------------------------------------------------------------------------
//  Description:
//  ISA regression for back-to-back RAW dependency correctness
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify correctness of back-to-back read-after-write (RAW) dependencies
//    - Verify forwarding/stalling prevents reading stale values
//  Test Flow:
//    1. Load an instruction sequence with RAW dependencies
//    2. Run to steady state and probe EAX/EBX
//    3. Compare the RAW_PROBE observations
//  Key Checkpoints:
//    - EAX and EBX both equal the expected value 5
//    - No incorrect results caused by RAW hazards
// ============================================================================

`timescale 1ns/1ns

module isa_raw_hazard_tb;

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

    logic [31: 0] code_mem [ 0: 255];

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    wire logic [31: 0] code_data_read = code_mem[code_address[ 9: 2]];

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

    // Check that a dependent instruction observes the producer's result without a RAW hazard.
    // Verification objectives:
    //   - Verify correctness of back-to-back read-after-write (RAW) dependencies
    //   - Verify forwarding/stalling prevents reading stale values
    // Key checkpoints:
    //   - EAX and EBX both equal the expected value 5
    //   - No incorrect results caused by RAW hazards
    // Test sequence:
    //   - Iterate over int i = 0; i < 256; i++ to apply/check each directed vector or index.
    //   - Drive code_mem[8'hFD] from 32'hEBC3_0100.
    //   - Drive code_mem[8'hFE] from 32'h9090_90FE.
    //   - Advance simulation time by 4 1 ns.
    //   - Wait for 400 posedge clk events before proceeding.
    //   - Emit a diagnostic/progress message (RAW_PROBE EAX=%08h EBX=%08h).
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++)
            code_mem[i] = 32'h9090_9090;
        // @FFF0: B8 05 00 00 00  mov eax,5
        //        01 C3            add ebx,eax
        //        EB FE            jmp $
        code_mem[8'hFC] = 32'h0000_05B8;
        code_mem[8'hFD] = 32'hEBC3_0100;
        code_mem[8'hFE] = 32'h9090_90FE;

        clk   = 1'b0;
        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (400) @(posedge clk);

        $display("RAW_PROBE EAX=%08h EBX=%08h", dut.u_rf_gpr_eax.o_EAX, dut.u_rf_gpr_ebx.o_EBX);

        // If block: Guard the following operations with dut.u_rf_gpr_eax.o_EAX === 32'h0000_0005 && dut.u_rf_gpr_ebx.o_EBX === 32'h0000_0005.
        if (dut.u_rf_gpr_eax.o_EAX === 32'h0000_0005 &&
            dut.u_rf_gpr_ebx.o_EBX === 32'h0000_0005)
            $display("PASS isa_raw_hazard_tb");
        else
            $display("FAIL isa_raw_hazard_tb: expected EAX=5 EBX=5");
        $finish;
    end

endmodule
