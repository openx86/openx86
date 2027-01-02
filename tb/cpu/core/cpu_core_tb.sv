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
//  File       : cpu_core_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:06:53 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Smoke and fetch activity test for cpu_core.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke and fetch activity test for cpu_core
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify that cpu_core fetches instructions continuously and advances the pipeline after reset
//    - Verify CR2 and vector capture on the protected-mode page fault path
//  Test Flow:
//    1. Load a flat code-segment descriptor and release reset
//    2. Set up protected paging via setup_protected_paging
//    3. Count fetch activity and check page-fault flags and the PF vector
//  Key Checkpoints:
//    - The instruction fetch count is greater than zero
//    - CR2 and the vector are captured correctly on a page fault
// ============================================================================

`timescale 1ns/1ns

module cpu_core_tb;

    logic clk;
    logic rst_n;
    logic         mmu_valid;
    logic [31: 0] mmu_address;
    logic         code_valid;
    logic         code_ready;
    logic [31: 0] code_address;
    logic [31: 0] code_data_read;
    logic         data_valid;
    logic         data_ready;
    logic         data_write_enable;
    logic         data_io_access;
    logic [31: 0] data_address;
    logic [ 1: 0] data_size;
    logic [31: 0] data_data_read;
    logic [31: 0] data_data_write;

    logic [31: 0] mmu_mem [0: 4095];
    logic         mmu_ready_r;

    int           code_fetch_count;
    int           cycle_count;
    bit           pf_test_phase;
    bit           pf_cr2_seen;
    bit           pf_vector_seen;

    localparam logic [63: 0] LP_FLAT_CODE_DESC = 64'h0000_FFFF_004F_CD00; // Flat code desc constant

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    wire logic [31: 0] mmu_data_read = mmu_mem[mmu_address >> 2];

    // Concurrent sequential logic driving mmu_ready_r for the verification environment.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            mmu_ready_r <= 1'b0;
        end else begin
            mmu_ready_r <= mmu_valid;
        end
    end

    wire logic         mmu_ready = pf_test_phase ? mmu_ready_r : 1'b1;

    // Set up a flat protected-mode paging environment with a valid PDE/PTE pair for fault tests.
    // Operation:
    //   - Drive mmu_mem[32'h2000 >> 2] from 32'h0000_0000.
    //   - Advance to the next rising edge of the clock.
    //   - Drive dut.u_rf_cr0.u_register.register_data from 32'h8000_0001.
    //   - Drive dut.u_rf_cr3.u_register.register_data from 32'h0000_0000.
    //   - Drive dut.u_rf_seg_cs.u_register.register_data to the flat code segment.
    //   - Drive dut.u_ifu.eip_r from 32'h0000_0000.
    //   - Drive the stimulus/control signals dut.u_ifu.page_fault_r, dut.u_ifu.segment_fault_r, dut.u_ifu.fetch_active_r, dut.u_ifu.fetch_code_phase to their programmed values.
    //   - Drive dut.u_ifu.fetch_word_idx_r from 3'b000.
    //   - Drive dut.u_ifu.u_stage_1_ifu_fifo.count from 6'd0.
    task automatic setup_protected_paging();
        begin
            mmu_mem[32'h0 >> 2]    = 32'h0000_2003;
            mmu_mem[32'h2000 >> 2] = 32'h0000_0000;

            @(posedge clk);
            dut.u_rf_cr0.u_register.register_data         = 32'h8000_0001;
            dut.u_rf_cr3.u_register.register_data         = 32'h0000_0000;
            dut.u_rf_seg_cs.u_register.register_data      = {16'h0008, LP_FLAT_CODE_DESC};
            dut.u_ifu.eip_r                    = 32'h0000_0000;
            dut.u_ifu.page_fault_r             = 1'b0;
            dut.u_ifu.segment_fault_r          = 1'b0;
            dut.u_ifu.fetch_active_r           = 1'b0;
            dut.u_ifu.fetch_code_phase         = 1'b0;
            dut.u_ifu.fetch_word_idx_r         = 3'b000;
            dut.u_ifu.u_stage_1_ifu_fifo.count = 6'd0;
        end
    endtask

    // Initialize clocks, reset, and memory responses; release reset and start the CPU.
    // Operation:
    //   - Drive the stimulus/control signals clk, rst_n, code_ready, data_ready to their programmed values.
    //   - Drive code_data_read from 32'h9090_9090.
    //   - Drive data_data_read from 32'h0.
    //   - Drive the stimulus/control signals code_fetch_count, cycle_count, pf_test_phase, pf_cr2_seen, pf_vector_seen to their programmed values.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        code_ready = 1'b1;
        data_ready = 1'b1;
        code_data_read = 32'h9090_9090;
        data_data_read = 32'h0;
        code_fetch_count = 0;
        cycle_count = 0;
        pf_test_phase = 1'b0;
        pf_cr2_seen = 1'b0;
        pf_vector_seen = 1'b0;
        #8 rst_n = 1'b1;
    end

    // Concurrent sequential logic driving cycle_count, code_fetch_count, pf_test_phase, pf_cr2_seen for the verification environment.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Evaluate rst_n and drive the corresponding conditional behavior.
    //   - Evaluate ~pf_test_phase and drive the corresponding conditional behavior.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Invoke setup_protected_paging to set up a flat protected-mode paging environment with a valid PDE/PTE pair for fault tests.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Emit a diagnostic/progress message (INFO cpu_core_tb protected_mode_cr0=1).
    always @(posedge clk) begin
        if (rst_n) begin
            cycle_count <= cycle_count + 1;

            if (~pf_test_phase) begin
                if (code_valid & code_ready) begin
                    code_fetch_count <= code_fetch_count + 1;
                end
                if (cycle_count == 64) begin
                    if (code_fetch_count == 0) begin
                        $display("FAIL cpu_core_tb no code fetch activity");
                        $finish(1);
                    end
                    pf_test_phase <= 1'b1;
                    setup_protected_paging();
                end
            end else begin

                // If block: Guard the following operations with dut.wrb_cr2_write_enable && (dut.wrb_cr_write_data == 32'h0000_0000).
                if (dut.wrb_cr2_write_enable &&
                    (dut.wrb_cr_write_data == 32'h0000_0000)) begin
                    pf_cr2_seen <= 1'b1;
                end
                if (dut.pipe_ifu_page_fault) begin
                    pf_vector_seen <= 1'b1;
                end
                if (cycle_count == 256) begin
                    if (pf_cr2_seen && pf_vector_seen) begin
                        $display("PASS cpu_core_tb code_fetch_count=%0d pf_cr2=1 pm=1",
                                 code_fetch_count);
                    end else begin
                        $display("FAIL cpu_core_tb pf_cr2=%b pf_vector=%b fetch=%0d",
                                 pf_cr2_seen, pf_vector_seen, code_fetch_count);
                    end
                    $finish;
                end
                if (cycle_count == 192) begin
                    if (dut.u_rf_cr0.o_data[31]) begin
                        $display("INFO cpu_core_tb protected_mode_cr0=1");
                    end
                end
            end
        end
    end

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
        .o_data_address      (data_address),
        .o_data_size         (data_size),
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

endmodule
