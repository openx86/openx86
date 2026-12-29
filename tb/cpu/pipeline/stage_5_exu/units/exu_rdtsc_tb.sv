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
//  File       : exu_rdtsc_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:35:26 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_rdtsc test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_rdtsc test
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module exu_rdtsc_tb;
    logic i_enable;
    logic i_write;
    logic [63: 0] i_write_data;
    logic [63: 0] o_tsc;
    logic clk;
    logic rst_n;

    exu_rdtsc u_dut (
        .i_enable     (i_enable),
        .i_write      (i_write),
        .i_write_data (i_write_data),
        .o_tsc        (o_tsc),
        .clk          (clk),
        .rst_n        (rst_n)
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
        i_enable = 1'b0;
        i_write = 1'b0;
        i_write_data = 64'd0;
        tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Reset mismatch");
        rst_n = 1'b1;
        i_enable = 1'b1;
        repeat (3) tick_clock();
        if (o_tsc !== 64'd3) $fatal(1, "Count mismatch");
        i_write = 1'b1;
        i_write_data = 64'hffff_ffff_ffff_fffe;
        tick_clock();
        if (o_tsc !== i_write_data) $fatal(1, "Write mismatch");
        i_write = 1'b0;
        repeat (2) tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Wrap mismatch");
        i_enable = 1'b0;
        tick_clock();
        if (o_tsc !== 64'd0) $fatal(1, "Hold mismatch");
        $display("PASS exu_rdtsc_tb");
        $finish;
    end
endmodule
