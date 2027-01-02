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
//  File       : rf_x86_eip_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:50 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking unit testbench for rf_x86_eip (architectural state register
//  slice) that verifies reset defaults, per-bit write-enable gating and
//  register read views.
// ----------------------------------------------------------------------------
//  Description:
//  Verify rf_x86_eip reset, write enable, and register views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_eip_tb;
    localparam int LP_WIDTH = 32; // Width of the value under test in bits
    localparam logic [LP_WIDTH-1: 0] LP_RESET = 32'h0000_fff0; // Reset constant
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic [15: 0] ip_view;
    rf_x86_eip dut (
        .i_write_enable (write_enable),
        .i_write_data   (write_data),
        .o_IP           (ip_view),
        .o_EIP          (read_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if (ip_view !== expected[15: 0]) $fatal(1, "FAIL %m IP view");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/core/register_file/rf_register_checks.svh"
endmodule
