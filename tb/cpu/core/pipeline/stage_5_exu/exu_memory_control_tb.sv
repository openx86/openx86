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
//  File       : exu_memory_control_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify exu_memory_control behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify exu_memory_control behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module exu_memory_control_tb;

    logic                               i_exu_data_io;
    logic                               i_exu_lsu_seg_force;
    logic        [ 2: 0]                i_exu_lsu_seg_index;
    logic        [31: 0]                i_exu_mem_addr;
    logic                               i_exu_mem_valid;
    logic        [31: 0]                i_exu_mem_wdata;
    logic                               i_exu_mem_we;
    logic        [31: 0]                i_data_data_read;
    logic                               i_lsu_mmu_busy;
    logic                               i_lsu_mmu_done;
    logic                               i_lsu_mmu_page_fault;
    logic        [31: 0]                i_lsu_mmu_physical_address;
    logic                               i_lsu_mmu_segment_fault;
    logic                               i_pipe_mem_ready;
    micro_op_t                          i_reg_uop;
    logic                               i_reg_uop_is_misc;
    logic                               o_mem_busy;
    logic                               o_mem_done;
    logic        [31: 0]                o_mem_rdata;
    logic        [31: 0]                o_lsu_mmu_effective_address;
    logic                               o_lsu_mmu_is_write;
    logic        [ 2: 0]                o_lsu_mmu_segment_index;
    logic                               o_lsu_mmu_start;
    logic        [31: 0]                o_pipe_mem_addr;
    logic                               o_pipe_mem_valid;
    logic        [31: 0]                o_pipe_mem_wdata;
    logic                               o_pipe_mem_we;
    logic                               clk;
    logic                               rst_n;

    exu_memory_control dut (
        .i_exu_data_io               (i_exu_data_io),
        .i_exu_lsu_seg_force         (i_exu_lsu_seg_force),
        .i_exu_lsu_seg_index         (i_exu_lsu_seg_index),
        .i_exu_mem_addr              (i_exu_mem_addr),
        .i_exu_mem_valid             (i_exu_mem_valid),
        .i_exu_mem_wdata             (i_exu_mem_wdata),
        .i_exu_mem_we                (i_exu_mem_we),
        .i_data_data_read            (i_data_data_read),
        .i_lsu_mmu_busy              (i_lsu_mmu_busy),
        .i_lsu_mmu_done              (i_lsu_mmu_done),
        .i_lsu_mmu_page_fault        (i_lsu_mmu_page_fault),
        .i_lsu_mmu_physical_address  (i_lsu_mmu_physical_address),
        .i_lsu_mmu_segment_fault     (i_lsu_mmu_segment_fault),
        .i_pipe_mem_ready            (i_pipe_mem_ready),
        .i_reg_uop                   (i_reg_uop),
        .i_reg_uop_is_misc           (i_reg_uop_is_misc),
        .o_mem_busy                  (o_mem_busy),
        .o_mem_done                  (o_mem_done),
        .o_mem_rdata                 (o_mem_rdata),
        .o_lsu_mmu_effective_address (o_lsu_mmu_effective_address),
        .o_lsu_mmu_is_write          (o_lsu_mmu_is_write),
        .o_lsu_mmu_segment_index     (o_lsu_mmu_segment_index),
        .o_lsu_mmu_start             (o_lsu_mmu_start),
        .o_pipe_mem_addr             (o_pipe_mem_addr),
        .o_pipe_mem_valid            (o_pipe_mem_valid),
        .o_pipe_mem_wdata            (o_pipe_mem_wdata),
        .o_pipe_mem_we               (o_pipe_mem_we),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_exu_data_io = '0;
        i_exu_lsu_seg_force = '0;
        i_exu_lsu_seg_index = '0;
        i_exu_mem_addr = '0;
        i_exu_mem_valid = '0;
        i_exu_mem_wdata = '0;
        i_exu_mem_we = '0;
        i_data_data_read = '0;
        i_lsu_mmu_busy = '0;
        i_lsu_mmu_done = '0;
        i_lsu_mmu_page_fault = '0;
        i_lsu_mmu_physical_address = '0;
        i_lsu_mmu_segment_fault = '0;
        i_pipe_mem_ready = '0;
        i_reg_uop = '0;
        i_reg_uop_is_misc = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_exu_mem_valid = 1'b1;
        i_exu_mem_addr = 32'h1234;
        i_exu_lsu_seg_force = 1'b1;
        i_exu_lsu_seg_index = 3'd3;
        #1;
        if (!o_lsu_mmu_start || o_lsu_mmu_segment_index != 3'd3)
            $fatal(1, "FAIL translation request");
        @(negedge clk);
        #1;
        i_lsu_mmu_busy = 1'b1;
        #1;
        i_lsu_mmu_busy = 1'b0;
        i_lsu_mmu_done = 1'b1;
        i_lsu_mmu_physical_address = 32'h81234;
        @(negedge clk);
        #1;
        i_lsu_mmu_done = 1'b0;
        #1;
        if (o_lsu_mmu_start || !o_mem_busy)
            $fatal(1, "FAIL translation hold");
        @(negedge clk);
        #1;
        if (!o_pipe_mem_valid || o_pipe_mem_addr != 32'h81234)
            $fatal(1, "FAIL translated request");
        i_pipe_mem_ready = 1'b1;
        i_data_data_read = 32'hcafef00d;
        @(negedge clk);
        #1;
        if (!o_mem_done || o_mem_rdata != 32'hcafef00d)
            $fatal(1, "FAIL read completion");
        i_exu_mem_addr = 32'h1238;
        i_exu_lsu_seg_index = 3'd2;
        #1;
        if (!o_lsu_mmu_start || o_lsu_mmu_segment_index != 3'd2)
            $fatal(1, "FAIL replacement translation segment");
        @(negedge clk);
        #1;
        i_lsu_mmu_done = 1'b1;
        i_exu_mem_addr = 32'h1240;
        i_exu_lsu_seg_index = 3'd1;
        #1;
        if (o_lsu_mmu_start)
            $fatal(1, "FAIL translation started during completion");
        @(negedge clk);
        #1;
        i_lsu_mmu_done = 1'b0;
        #1;
        if (!o_lsu_mmu_start || o_lsu_mmu_segment_index != 3'd1)
            $fatal(1, "FAIL completion preserved the wrong request");
        $display("PASS exu_memory_control_tb");
        $finish;
    end

endmodule
