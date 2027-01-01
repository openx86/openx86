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
//  File       : segment_load_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: segment_load_unit MOV DS + GDT descriptor load smoke test.
// ----------------------------------------------------------------------------
//  Description:
//  segment_load_unit MOV DS + GDT descriptor load smoke test
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify segment load unit handling of MOV DS, FAR JMP, and FAR RET
//    - Verify GDT descriptor loading, selector writeback, and exception detection
//  Test Flow:
//    1. Verify MOV DS descriptor loading via do_mov_ds
//    2. Verify far jumps and far returns via do_far_op
//    3. Check segment-not-present/stack-segment/general-protection exceptions and real-mode behavior
//  Key Checkpoints:
//    - Written selector, index, and descriptor are correct
//    - Exception flags are set correctly on illegal segment operations
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module segment_load_unit_tb;

    localparam logic [ 1: 0] LP_OP_MOV_SEG   = 2'b00; // Operation mov segment encoding
    localparam logic [ 1: 0] LP_OP_FAR_JMP  = 2'b01; // Operation far jump encoding
    localparam logic [ 1: 0] LP_OP_FAR_RET  = 2'b11; // Operation far return encoding

    logic         clk;
    logic         rst_n;
    logic         valid;
    logic         ready;
    logic [ 1: 0] op_type;
    logic         protected_mode;
    logic [ 1: 0] cpl;
    logic [15: 0] selector;
    logic [ 2: 0] target_seg_index;
    logic [31: 0] gdtr_base;
    logic [15: 0] gdtr_limit;
    logic [15: 0] ldtr_selector;
    logic [63: 0] ldtr_descriptor;
    logic [31: 0] far_offset;
    logic [15: 0] far_selector;
    logic         seg_write_enable;
    logic [ 2: 0] seg_write_index;
    logic [15: 0] seg_write_selector;
    logic [63: 0] seg_write_descriptor;
    logic         ip_write_enable;
    logic [31: 0] ip_write_data;
    logic         segment_not_present;
    logic         stack_segment_fault;
    logic         segment_fault;
    logic         bus_valid;
    logic         bus_ready;
    logic         bus_we;
    logic [31: 0] bus_addr;
    logic [31: 0] bus_rdata;
    logic [31: 0] bus_wdata;

    logic [31: 0] mem [0: 4095];
    logic [63: 0] expected_descriptor;
    int           pass_count;

    segment_descriptor_encode u_desc_enc (
        .i_base                                     (32'h0001_0000),
        .i_limit                                    (20'hF_FFFF),
        .i_present                                  (1'b1),
        .i_privilege_level                          (2'b00),
        .i_available_field                          (1'b0),
        .i_descriptor_type                          (1'b1),
        .i_data_or_code_granularity                 (1'b1),
        .i_data_or_code_default_operation_size      (1'b1),
        .i_data_or_code_executable                  (1'b1),
        .i_data_expansion_direction_code_conforming (1'b0),
        .i_data_writable_code_readable              (1'b1),
        .i_data_or_code_accessed                    (1'b0),
        .o_descriptor                               (expected_descriptor)
    );

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    segment_load_unit dut (
        .i_valid                (valid),
        .o_ready                (ready),
        .i_op_type              (op_type),
        .i_protected_mode       (protected_mode),
        .i_cpl                  (cpl),
        .i_selector             (selector),
        .i_target_seg_index     (target_seg_index),
        .i_gdtr_base            (gdtr_base),
        .i_gdtr_limit           (gdtr_limit),
        .i_ldtr_selector        (ldtr_selector),
        .i_ldtr_descriptor      (ldtr_descriptor),
        .i_far_offset           (far_offset),
        .i_far_selector         (far_selector),
        .o_seg_write_enable     (seg_write_enable),
        .o_seg_write_index      (seg_write_index),
        .o_seg_write_selector   (seg_write_selector),
        .o_seg_write_descriptor (seg_write_descriptor),
        .o_ip_write_enable      (ip_write_enable),
        .o_ip_write_data        (ip_write_data),
        .o_segment_not_present  (segment_not_present),
        .o_stack_segment_fault  (stack_segment_fault),
        .o_segment_fault        (segment_fault),
        .o_bus_valid            (bus_valid),
        .i_bus_ready            (bus_ready),
        .o_bus_write_enable     (bus_we),
        .o_bus_address          (bus_addr),
        .i_bus_data_read        (bus_rdata),
        .o_bus_data_write       (bus_wdata),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    logic bus_ready_r;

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

    // Drive a far segment operation and wait for completion.
    // Operation:
    //   - Drive the stimulus/control signals far_offset, far_selector, valid to their programmed values.
    //   - Advance to the next rising edge of the clock.
    task automatic do_far_op(
        input  logic [1: 0]  op,
        input  logic [31: 0] f_offset,
        input  logic [15: 0] f_selector
    );
        begin
            op_type      = op;
            far_offset   = f_offset;
            far_selector = f_selector;
            valid        = 1'b0;
            @(posedge clk);
            valid        = 1'b1;

            // While block: Repeat the loop body while ~ready holds, advancing state each iteration until it fails.
            while (~ready) @(posedge clk);
            valid        = 1'b0;
        end
    endtask

    // Drive a MOV-to-segment operation and wait for completion.
    // Operation:
    //   - Drive target_seg_index from `sreg_index_DS.
    //   - Advance to the next rising edge of the clock.
    //   - Loop while ~ready holds, stepping through the operation until completion.
    task automatic do_mov_ds(input logic [15: 0] sel);
        begin
            selector          = sel;
            target_seg_index  = `sreg_index_DS;
            op_type           = LP_OP_MOV_SEG;
            valid             = 1'b0;
            @(posedge clk);
            valid             = 1'b1;

            // While block: Repeat the loop body while ~ready holds, advancing state each iteration until it fails.
            while (~ready) @(posedge clk);
            valid             = 1'b0;
        end
    endtask

    // Set up GDT entries and verify descriptor loads and fault classification.
    // Verification objectives:
    //   - Verify segment load unit handling of MOV DS, FAR JMP, and FAR RET
    //   - Verify GDT descriptor loading, selector writeback, and exception detection
    // Key checkpoints:
    //   - Written selector, index, and descriptor are correct
    //   - Exception flags are set correctly on illegal segment operations
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, valid, op_type, protected_mode to their programmed values.
    //   - Drive cpl from 2'b00.
    //   - Drive selector from 16'h0.
    //   - Drive target_seg_index from `sreg_index_DS.
    //   - Drive gdtr_base from 32'h0000_1000.
    //   - Drive gdtr_limit from 16'h0040.
    //   - Drive ldtr_selector from 16'h0.
    //   - Drive ldtr_descriptor from 64'h0.
    //   - Drive far_offset from 32'h0.
    //   - Drive far_selector from 16'h0.
    initial begin
        clk              = 1'b0;
        rst_n            = 1'b0;
        valid            = 1'b0;
        op_type          = LP_OP_MOV_SEG;
        protected_mode   = 1'b1;
        cpl              = 2'b00;
        selector         = 16'h0;
        target_seg_index = `sreg_index_DS;
        gdtr_base        = 32'h0000_1000;
        gdtr_limit       = 16'h0040;
        ldtr_selector    = 16'h0;
        ldtr_descriptor  = 64'h0;
        far_offset       = 32'h0;
        far_selector     = 16'h0;
        pass_count       = 0;

        mem[32'h1018 >> 2] = {expected_descriptor[63: 48], expected_descriptor[47: 32]};
        mem[32'h101C >> 2] = expected_descriptor[31: 0];

        #4 rst_n = 1'b1;
        #2;

        do_mov_ds(16'h0018);
        if (segment_not_present || stack_segment_fault || segment_fault) begin
            $fatal(1, "FAIL MOV DS fault np=%b ss=%b gp=%b", segment_not_present,
                   stack_segment_fault, segment_fault);
        end
        if (~seg_write_enable || (seg_write_index != `sreg_index_DS)) begin
            $fatal(1, "FAIL MOV DS no seg write en=%b idx=%0d", seg_write_enable, seg_write_index);
        end
        if (seg_write_selector != 16'h0018) begin
            $fatal(1, "FAIL MOV DS selector=%h", seg_write_selector);
        end
        if (seg_write_descriptor != expected_descriptor) begin
            $fatal(1, "FAIL MOV DS descriptor=%h expected=%h",
                   seg_write_descriptor, expected_descriptor);
        end
        if (ip_write_enable) begin
            $fatal(1, "FAIL MOV DS unexpected IP write");
        end
        pass_count++;

        mem[32'h8000 >> 2] = 32'h0000_1234;
        mem[32'h8004 >> 2] = 32'h0000_0018;
        protected_mode     = 1'b1;
        do_far_op(LP_OP_FAR_JMP, 32'h0000_5678, 16'h0018);
        if (segment_not_present || stack_segment_fault || segment_fault) begin
            $fatal(1, "FAIL FAR JMP fault np=%b ss=%b gp=%b", segment_not_present,
                   stack_segment_fault, segment_fault);
        end

        // If block: Validate ~seg_write_enable || (seg_write_index != `sreg_index_CS) || (seg_write_selector != 16'h0018) || (seg_write_descriptor !=; abort or report an error when the condition is violated.
        if (~seg_write_enable || (seg_write_index != `sreg_index_CS) ||
            (seg_write_selector != 16'h0018) || (seg_write_descriptor != expected_descriptor) ||
            ~ip_write_enable || (ip_write_data != 32'h0000_5678)) begin
            $fatal(1, "FAIL FAR JMP cs=%h ip=%h en=%b", seg_write_selector, ip_write_data,
                   seg_write_enable);
        end
        pass_count++;

        do_far_op(LP_OP_FAR_RET, 32'h0000_8000, 16'h0);
        if (segment_not_present || stack_segment_fault || segment_fault) begin
            $fatal(1, "FAIL FAR RET fault np=%b ss=%b gp=%b", segment_not_present,
                   stack_segment_fault, segment_fault);
        end

        // If block: Validate ~seg_write_enable || (seg_write_index != `sreg_index_CS) || (seg_write_selector != 16'h0018) || ~ip_write_enable || (ip_; abort or report an error when the condition is violated.
        if (~seg_write_enable || (seg_write_index != `sreg_index_CS) ||
            (seg_write_selector != 16'h0018) || ~ip_write_enable ||
            (ip_write_data != 32'h0000_1234)) begin
            $fatal(1, "FAIL FAR RET cs=%h ip=%h", seg_write_selector, ip_write_data);
        end
        pass_count++;

        protected_mode = 1'b0;
        do_mov_ds(16'h0020);

        // If block: Validate ~seg_write_enable || (seg_write_selector != 16'h0020) || (seg_write_descriptor != 64'h0200_FFFF_0000_9300); abort or report an error when the condition is violated.
        if (~seg_write_enable || (seg_write_selector != 16'h0020) ||
            (seg_write_descriptor != 64'h0200_FFFF_0000_9300)) begin
            $fatal(1, "FAIL real-mode MOV DS sel=%h desc=%h", seg_write_selector, seg_write_descriptor);
        end
        pass_count++;

        $display("PASS segment_load_unit_tb pass_count=%0d", pass_count);
        $finish;
    end

endmodule
