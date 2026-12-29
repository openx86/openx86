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
//  File       : wbu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for wbu that verifies the combinational forwarding
//  of every write-back bus and stage handshake, reporting PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  Directed testbench for wbu write-back aggregation
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify combinational forwarding of every writeback bus in the writeback stage
//    - Verify stage handshake signals
//  Test Flow:
//    1. Apply writeback inputs for each bus via check_cond
//    2. Check data forwarded to the output buses
//    3. Verify handshake signal behavior
//  Key Checkpoints:
//    - Writeback data from every bus is forwarded correctly
//    - Handshake signals follow the protocol
// ============================================================================

`timescale 1ns/1ps

module wbu_tb;

    logic        i_stage4_valid;
    logic        o_stage_valid;
    logic        i_stage5_ready;
    logic        o_stage4_ready;

    logic        i_gpr_write_enable;
    logic [ 2: 0] i_gpr_write_index;
    logic [31: 0] i_gpr_write_data;
    logic        o_gpr_write_enable;
    logic [ 2: 0] o_gpr_write_index;
    logic [31: 0] o_gpr_write_data;

    logic        i_sreg_write_enable;
    logic [ 2: 0] i_sreg_write_index;
    logic [15: 0] i_sreg_write_selector;
    logic [63: 0] i_sreg_write_descriptor;
    logic        o_sreg_write_enable;
    logic [ 2: 0] o_sreg_write_index;
    logic [15: 0] o_sreg_write_selector;
    logic [63: 0] o_sreg_write_descriptor;

    logic        i_flags_write_enable;
    logic [31: 0] i_flags_write_data;
    logic        o_flags_write_enable;
    logic [31: 0] o_flags_write_data;

    logic        i_ip_write_enable;
    logic [31: 0] i_ip_write_data;
    logic        o_ip_write_enable;
    logic [31: 0] o_ip_write_data;

    logic        i_cr_write_enable;
    logic [ 2: 0] i_cr_write_index;
    logic [31: 0] i_cr_write_data;
    logic        o_cr_write_enable;
    logic [ 2: 0] o_cr_write_index;
    logic [31: 0] o_cr_write_data;

    logic        i_dr_write_enable;
    logic [ 2: 0] i_dr_write_index;
    logic [31: 0] i_dr_write_data;
    logic        o_dr_write_enable;
    logic [ 2: 0] o_dr_write_index;
    logic [31: 0] o_dr_write_data;

    logic        i_tr_write_enable;
    logic [ 2: 0] i_tr_write_index;
    logic [31: 0] i_tr_write_data;
    logic        o_tr_write_enable;
    logic [ 2: 0] o_tr_write_index;
    logic [31: 0] o_tr_write_data;

    logic        i_gdtr_write_enable;
    logic [15: 0] i_gdtr_write_limit;
    logic [31: 0] i_gdtr_write_base;
    logic        o_gdtr_write_enable;
    logic [15: 0] o_gdtr_write_limit;
    logic [31: 0] o_gdtr_write_base;

    logic        i_idtr_write_enable;
    logic [15: 0] i_idtr_write_limit;
    logic [31: 0] i_idtr_write_base;
    logic        o_idtr_write_enable;
    logic [15: 0] o_idtr_write_limit;
    logic [31: 0] o_idtr_write_base;

    logic        i_mem_valid;
    logic        i_mem_write_enable;
    logic [31: 0] i_mem_address;
    logic [31: 0] i_mem_write_data;
    logic        o_mem_valid;
    logic        o_mem_write_enable;
    logic [31: 0] o_mem_address;
    logic [31: 0] o_mem_write_data;

    logic        clk;
    logic        rst_n;

    wbu u_dut (
        .i_stage4_valid          (i_stage4_valid),
        .o_stage_valid           (o_stage_valid),
        .i_stage5_ready          (i_stage5_ready),
        .o_stage4_ready          (o_stage4_ready),
        .i_gpr_write_enable      (i_gpr_write_enable),
        .i_gpr_write_index       (i_gpr_write_index),
        .i_gpr_write_data        (i_gpr_write_data),
        .o_gpr_write_enable      (o_gpr_write_enable),
        .o_gpr_write_index       (o_gpr_write_index),
        .o_gpr_write_data        (o_gpr_write_data),
        .i_sreg_write_enable     (i_sreg_write_enable),
        .i_sreg_write_index      (i_sreg_write_index),
        .i_sreg_write_selector   (i_sreg_write_selector),
        .i_sreg_write_descriptor (i_sreg_write_descriptor),
        .o_sreg_write_enable     (o_sreg_write_enable),
        .o_sreg_write_index      (o_sreg_write_index),
        .o_sreg_write_selector   (o_sreg_write_selector),
        .o_sreg_write_descriptor (o_sreg_write_descriptor),
        .i_flags_write_enable    (i_flags_write_enable),
        .i_flags_write_data      (i_flags_write_data),
        .o_flags_write_enable    (o_flags_write_enable),
        .o_flags_write_data      (o_flags_write_data),
        .i_ip_write_enable       (i_ip_write_enable),
        .i_ip_write_data         (i_ip_write_data),
        .o_ip_write_enable       (o_ip_write_enable),
        .o_ip_write_data         (o_ip_write_data),
        .i_cr_write_enable       (i_cr_write_enable),
        .i_cr_write_index        (i_cr_write_index),
        .i_cr_write_data         (i_cr_write_data),
        .o_cr_write_enable       (o_cr_write_enable),
        .o_cr_write_index        (o_cr_write_index),
        .o_cr_write_data         (o_cr_write_data),
        .i_dr_write_enable       (i_dr_write_enable),
        .i_dr_write_index        (i_dr_write_index),
        .i_dr_write_data         (i_dr_write_data),
        .o_dr_write_enable       (o_dr_write_enable),
        .o_dr_write_index        (o_dr_write_index),
        .o_dr_write_data         (o_dr_write_data),
        .i_tr_write_enable       (i_tr_write_enable),
        .i_tr_write_index        (i_tr_write_index),
        .i_tr_write_data         (i_tr_write_data),
        .o_tr_write_enable       (o_tr_write_enable),
        .o_tr_write_index        (o_tr_write_index),
        .o_tr_write_data         (o_tr_write_data),
        .i_gdtr_write_enable     (i_gdtr_write_enable),
        .i_gdtr_write_limit      (i_gdtr_write_limit),
        .i_gdtr_write_base       (i_gdtr_write_base),
        .o_gdtr_write_enable     (o_gdtr_write_enable),
        .o_gdtr_write_limit      (o_gdtr_write_limit),
        .o_gdtr_write_base       (o_gdtr_write_base),
        .i_idtr_write_enable     (i_idtr_write_enable),
        .i_idtr_write_limit      (i_idtr_write_limit),
        .i_idtr_write_base       (i_idtr_write_base),
        .o_idtr_write_enable     (o_idtr_write_enable),
        .o_idtr_write_limit      (o_idtr_write_limit),
        .o_idtr_write_base       (o_idtr_write_base),
        .i_mem_valid             (i_mem_valid),
        .i_mem_write_enable      (i_mem_write_enable),
        .i_mem_address           (i_mem_address),
        .i_mem_write_data        (i_mem_write_data),
        .o_mem_valid             (o_mem_valid),
        .o_mem_write_enable      (o_mem_write_enable),
        .o_mem_address           (o_mem_address),
        .o_mem_write_data        (o_mem_write_data),
        .clk                     (clk),
        .rst_n                   (rst_n)
    );

    // Report a labeled failure and stop the simulation when a condition is false.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic check_cond(input logic cond, input string msg);
        if (!cond) begin
            $display("FAIL wbu_tb: %s", msg);
            $finish(1);
        end
    endtask

    // Exercise writeback of GPRs, segments, flags, IP, and control registers.
    // Verification objectives:
    //   - Verify combinational forwarding of every writeback bus in the writeback stage
    //   - Verify stage handshake signals
    // Key checkpoints:
    //   - Writeback data from every bus is forwarded correctly
    //   - Handshake signals follow the protocol
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_stage4_valid, i_stage5_ready, i_gpr_write_enable to their programmed values.
    //   - Drive i_gpr_write_index from 3'd0.
    //   - Drive i_gpr_write_data from 32'h0.
    //   - Drive i_sreg_write_index from 3'd0.
    //   - Drive i_sreg_write_selector from 16'h0.
    //   - Drive i_sreg_write_descriptor from 64'h0.
    //   - Drive i_flags_write_data from 32'h0.
    //   - Drive i_ip_write_data from 32'h0.
    //   - Drive i_cr_write_index from 3'd0.
    //   - Drive i_cr_write_data from 32'h0.
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        i_stage4_valid = 1'b0;
        i_stage5_ready = 1'b0;
        i_gpr_write_enable = 1'b0;
        i_gpr_write_index = 3'd0;
        i_gpr_write_data = 32'h0;
        i_sreg_write_enable = 1'b0;
        i_sreg_write_index = 3'd0;
        i_sreg_write_selector = 16'h0;
        i_sreg_write_descriptor = 64'h0;
        i_flags_write_enable = 1'b0;
        i_flags_write_data = 32'h0;
        i_ip_write_enable = 1'b0;
        i_ip_write_data = 32'h0;
        i_cr_write_enable = 1'b0;
        i_cr_write_index = 3'd0;
        i_cr_write_data = 32'h0;
        i_dr_write_enable = 1'b0;
        i_dr_write_index = 3'd0;
        i_dr_write_data = 32'h0;
        i_tr_write_enable = 1'b0;
        i_tr_write_index = 3'd0;
        i_tr_write_data = 32'h0;
        i_gdtr_write_enable = 1'b0;
        i_gdtr_write_limit = 16'h0;
        i_gdtr_write_base = 32'h0;
        i_idtr_write_enable = 1'b0;
        i_idtr_write_limit = 16'h0;
        i_idtr_write_base = 32'h0;
        i_mem_valid = 1'b0;
        i_mem_write_enable = 1'b0;
        i_mem_address = 32'h0;
        i_mem_write_data = 32'h0;

        #1;
        // Phase 1: all enables low, handshake inactive.
        check_cond(o_stage_valid == 1'b0, "stage_valid should be low");
        check_cond(o_stage4_ready == 1'b0, "stage4_ready should be low");
        check_cond(o_gpr_write_enable == 1'b0, "gpr write enable should be low");

        // Phase 2: drive every bus with a unique pattern and check forwarding.
        i_stage4_valid = 1'b1;
        i_stage5_ready = 1'b1;
        i_gpr_write_enable = 1'b1;
        i_gpr_write_index = 3'd5;
        i_gpr_write_data = 32'hDEAD_BEEF;
        i_sreg_write_enable = 1'b1;
        i_sreg_write_index = 3'd2;
        i_sreg_write_selector = 16'h1234;
        i_sreg_write_descriptor = 64'h0123_4567_89AB_CDEF;
        i_flags_write_enable = 1'b1;
        i_flags_write_data = 32'h0000_0A57;
        i_ip_write_enable = 1'b1;
        i_ip_write_data = 32'hCAFE_BABE;
        i_cr_write_enable = 1'b1;
        i_cr_write_index = 3'd3;
        i_cr_write_data = 32'h0010_0000;
        i_dr_write_enable = 1'b1;
        i_dr_write_index = 3'd6;
        i_dr_write_data = 32'hFFFF_0000;
        i_tr_write_enable = 1'b1;
        i_tr_write_index = 3'd7;
        i_tr_write_data = 32'h0000_FFFF;
        i_gdtr_write_enable = 1'b1;
        i_gdtr_write_limit = 16'h00FF;
        i_gdtr_write_base = 32'h0001_0000;
        i_idtr_write_enable = 1'b1;
        i_idtr_write_limit = 16'h03FF;
        i_idtr_write_base = 32'h0002_0000;
        i_mem_valid = 1'b1;
        i_mem_write_enable = 1'b1;
        i_mem_address = 32'h8000_1000;
        i_mem_write_data = 32'h55AA_33CC;
        #1;

        check_cond(o_stage_valid == 1'b1, "stage_valid forward failed");
        check_cond(o_stage4_ready == 1'b1, "stage4_ready forward failed");
        check_cond(o_gpr_write_enable && (o_gpr_write_index == 3'd5) &&
                   (o_gpr_write_data == 32'hDEAD_BEEF), "gpr forward failed");
        check_cond(o_sreg_write_enable && (o_sreg_write_index == 3'd2) &&
                   (o_sreg_write_selector == 16'h1234) &&
                   (o_sreg_write_descriptor == 64'h0123_4567_89AB_CDEF), "sreg forward failed");
        check_cond(o_flags_write_enable && (o_flags_write_data == 32'h0000_0A57), "flags forward failed");
        check_cond(o_ip_write_enable && (o_ip_write_data == 32'hCAFE_BABE), "ip forward failed");
        check_cond(o_cr_write_enable && (o_cr_write_index == 3'd3) &&
                   (o_cr_write_data == 32'h0010_0000), "cr forward failed");
        check_cond(o_dr_write_enable && (o_dr_write_index == 3'd6) &&
                   (o_dr_write_data == 32'hFFFF_0000), "dr forward failed");
        check_cond(o_tr_write_enable && (o_tr_write_index == 3'd7) &&
                   (o_tr_write_data == 32'h0000_FFFF), "tr forward failed");
        check_cond(o_gdtr_write_enable && (o_gdtr_write_limit == 16'h00FF) &&
                   (o_gdtr_write_base == 32'h0001_0000), "gdtr forward failed");
        check_cond(o_idtr_write_enable && (o_idtr_write_limit == 16'h03FF) &&
                   (o_idtr_write_base == 32'h0002_0000), "idtr forward failed");
        check_cond(o_mem_valid && o_mem_write_enable &&
                   (o_mem_address == 32'h8000_1000) &&
                   (o_mem_write_data == 32'h55AA_33CC), "mem forward failed");

        // Phase 3: invert handshake controls and deassert enables.
        i_stage4_valid = 1'b0;
        i_stage5_ready = 1'b0;
        i_gpr_write_enable = 1'b0;
        i_mem_valid = 1'b0;
        #1;
        check_cond(o_stage_valid == 1'b0, "stage_valid did not follow stage4_valid");
        check_cond(o_stage4_ready == 1'b0, "stage4_ready did not follow stage5_ready");
        check_cond(o_gpr_write_enable == 1'b0, "gpr write enable did not clear");
        check_cond(o_mem_valid == 1'b0, "mem valid did not clear");

        $display("wbu_tb PASS");
        $finish;
    end

endmodule
