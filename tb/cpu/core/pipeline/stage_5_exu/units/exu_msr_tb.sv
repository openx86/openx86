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
//  File       : exu_msr_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_msr test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_msr test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

`include "tb/cpu/core/pipeline/stage_5_exu/units/msr_test_fixture.svh"

module exu_msr_tb;
    logic i_valid;
    logic i_write;
    logic [31: 0] i_address;
    logic [31: 0] i_eax;
    logic [31: 0] i_edx;
    logic [63: 0] i_tsc;
    logic i_pmc_user;
    logic o_pmc_valid;
    logic [63: 0] o_pmc_data;
    logic o_address_valid;
    logic [31: 0] o_eax;
    logic [31: 0] o_edx;
    logic [31: 0] o_sysenter_cs;
    logic [31: 0] o_sysenter_esp;
    logic [31: 0] o_sysenter_eip;
    logic clk;
    logic rst_n;

    msr_test_fixture u_dut (
        .i_valid         (i_valid),
        .i_write         (i_write),
        .i_address       (i_address),
        .i_eax           (i_eax),
        .i_edx           (i_edx),
        .i_tsc           (i_tsc),
        .i_pmc_user      (i_pmc_user),
        .o_pmc_valid     (o_pmc_valid),
        .o_pmc_data      (o_pmc_data),
        .o_address_valid (o_address_valid),
        .o_eax           (o_eax),
        .o_edx           (o_edx),
        .o_sysenter_cs   (o_sysenter_cs),
        .o_sysenter_esp  (o_sysenter_esp),
        .o_sysenter_eip  (o_sysenter_eip),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    task automatic tick_clock;
        #1;
        clk = 1'b1;
        #1;
        clk = 1'b0;
        #1;
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        i_valid = 1'b0;
        i_write = 1'b0;
        i_address = 32'h174;
        i_eax = 32'd0;
        i_edx = 32'd0;
        i_tsc = 64'h1234_5678_abcd_ef01;
        i_pmc_user = 1'b0;
        tick_clock();
        rst_n = 1'b1;
        i_valid = 1'b1;
        i_write = 1'b1;
        i_eax = 32'h1122_3344;
        i_edx = 32'h5566_7788;
        tick_clock();
        i_write = 1'b0;
        #1;
        if (!o_address_valid || {o_edx, o_eax} !== 64'h5566_7788_1122_3344 ||
            o_sysenter_cs !== 32'h1122_3344) $fatal(1, "SYSENTER MSR mismatch");
        i_address = 32'h10;
        #1;
        if (!o_address_valid || {o_edx, o_eax} !== i_tsc) $fatal(1, "TSC read mismatch");
        i_address = 32'h277;
        i_valid = 1'b0;
        i_write = 1'b1;
        tick_clock();
        i_write = 1'b0;
        if ({o_edx, o_eax} !== 64'h0007_0406_0007_0406) $fatal(1, "Invalid write changed PAT");
        i_address = 32'hffff_ffff;
        #1;
        if (o_address_valid || o_pmc_valid || {o_edx, o_eax} !== 64'd0) $fatal(1, "Invalid address accepted");
        $display("PASS exu_msr_tb");
        $finish;
    end
endmodule
