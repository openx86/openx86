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
//  File       : pipeline_bus_arbiter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify pipeline_bus_arbiter behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify pipeline_bus_arbiter behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module pipeline_bus_arbiter_tb;

    logic        [31: 0]                i_eiu_mem_addr;
    logic        [ 1: 0]                i_eiu_mem_size;
    logic                               i_eiu_mem_valid;
    logic        [31: 0]                i_eiu_mem_wdata;
    logic                               i_eiu_mem_we;
    logic                               i_exu_data_io;
    logic        [ 1: 0]                i_exu_mem_size;
    logic                               i_data_ready;
    logic                               i_idu_busy;
    logic        [31: 0]                i_pipe_mem_addr;
    logic                               i_pipe_mem_valid;
    logic        [31: 0]                i_pipe_mem_wdata;
    logic                               i_pipe_mem_we;
    logic        [31: 0]                i_slu_bus_addr;
    logic                               i_slu_bus_valid;
    logic        [31: 0]                i_slu_bus_wdata;
    logic                               i_slu_bus_we;
    logic                               i_slu_busy;
    logic        [31: 0]                o_data_address;
    logic        [31: 0]                o_data_data_write;
    logic                               o_data_io_access;
    logic        [ 1: 0]                o_data_size;
    logic                               o_data_valid;
    logic                               o_data_write_enable;
    logic                               o_pipe_mem_ready;

    pipeline_bus_arbiter dut (
        .i_eiu_mem_addr      (i_eiu_mem_addr),
        .i_eiu_mem_size      (i_eiu_mem_size),
        .i_eiu_mem_valid     (i_eiu_mem_valid),
        .i_eiu_mem_wdata     (i_eiu_mem_wdata),
        .i_eiu_mem_we        (i_eiu_mem_we),
        .i_exu_data_io       (i_exu_data_io),
        .i_exu_mem_size      (i_exu_mem_size),
        .i_data_ready        (i_data_ready),
        .i_idu_busy          (i_idu_busy),
        .i_pipe_mem_addr     (i_pipe_mem_addr),
        .i_pipe_mem_valid    (i_pipe_mem_valid),
        .i_pipe_mem_wdata    (i_pipe_mem_wdata),
        .i_pipe_mem_we       (i_pipe_mem_we),
        .i_slu_bus_addr      (i_slu_bus_addr),
        .i_slu_bus_valid     (i_slu_bus_valid),
        .i_slu_bus_wdata     (i_slu_bus_wdata),
        .i_slu_bus_we        (i_slu_bus_we),
        .i_slu_busy          (i_slu_busy),
        .o_data_address      (o_data_address),
        .o_data_data_write   (o_data_data_write),
        .o_data_io_access    (o_data_io_access),
        .o_data_size         (o_data_size),
        .o_data_valid        (o_data_valid),
        .o_data_write_enable (o_data_write_enable),
        .o_pipe_mem_ready    (o_pipe_mem_ready)
    );

    initial begin
        i_eiu_mem_addr = '0;
        i_eiu_mem_size = '0;
        i_eiu_mem_valid = '0;
        i_eiu_mem_wdata = '0;
        i_eiu_mem_we = '0;
        i_exu_data_io = '0;
        i_exu_mem_size = '0;
        i_data_ready = '0;
        i_idu_busy = '0;
        i_pipe_mem_addr = '0;
        i_pipe_mem_valid = '0;
        i_pipe_mem_wdata = '0;
        i_pipe_mem_we = '0;
        i_slu_bus_addr = '0;
        i_slu_bus_valid = '0;
        i_slu_bus_wdata = '0;
        i_slu_bus_we = '0;
        i_slu_busy = '0;
        #1;
        i_pipe_mem_valid = 1'b1;
        i_pipe_mem_addr = 32'h1111;
        i_exu_data_io = 1'b1;
        i_data_ready = 1'b1;
        #1;
        if (!o_data_valid || !o_data_io_access || !o_pipe_mem_ready || o_data_address != 32'h1111)
            $fatal(1, "FAIL execution bus");
        i_idu_busy = 1'b1;
        i_eiu_mem_valid = 1'b1;
        i_eiu_mem_addr = 32'h2222;
        #1;
        if (!o_data_valid || o_data_io_access || o_pipe_mem_ready || o_data_address != 32'h2222)
            $fatal(1, "FAIL interrupt bus");
        i_slu_busy = 1'b1;
        i_slu_bus_valid = 1'b1;
        i_slu_bus_addr = 32'h3333;
        #1;
        if (!o_data_valid || o_data_address != 32'h3333 || o_data_size != 2'b10)
            $fatal(1, "FAIL segment bus priority");
        $display("PASS pipeline_bus_arbiter_tb");
        $finish;
    end

endmodule
