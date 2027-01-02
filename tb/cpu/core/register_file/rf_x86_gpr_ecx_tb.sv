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
//  File       : rf_x86_gpr_ecx_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:50 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking unit testbench for rf_x86_gpr_ecx (general-purpose register
//  slice) that verifies reset defaults, per-bit write-enable gating and
//  register read views.
// ----------------------------------------------------------------------------
//  Description:
//  Verify rf_x86_gpr_ecx reset, write enable, and register views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_gpr_ecx_tb;
    localparam int LP_WIDTH = 32; // Width of the value under test in bits
    localparam logic [LP_WIDTH-1: 0] LP_RESET = '0; // Reset constant
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic word_enable;
    logic [15: 0] word_data;
    logic [15: 0] word_view;
    logic low_enable, high_enable;
    logic [7: 0] low_data, high_data, low_view, high_view;
    rf_x86_gpr_ecx dut (
        .i_write_enable_ECX (write_enable),
        .i_write_data_ECX   (write_data),
        .o_ECX              (read_data),
        .i_write_enable_CX  (word_enable),
        .i_write_data_CX    (word_data),
        .o_CX               (word_view),
        .i_write_enable_CL  (low_enable),
        .i_write_enable_CH  (high_enable),
        .i_write_data_CL    (low_data),
        .i_write_data_CH    (high_data),
        .o_CL               (low_view),
        .o_CH               (high_view),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if ({word_view, high_view, low_view} !== {expected[15: 0], expected[15: 0]})
            $fatal(1, "FAIL %m partial views");
    endtask

    task automatic test_partial;
        write_data = 32'h1234_5678;
        write_enable = 1'b1;
        tick();
        write_enable = 1'b0;
        word_enable = 1'b0;
        low_enable = 1'b1;
        high_enable = 1'b0;
        low_data = 8'hab;
        tick();
        check_value(32'h1234_56ab);
        low_enable = 1'b0;
        high_enable = 1'b1;
        high_data = 8'hcd;
        tick();
        check_value(32'h1234_cdab);
        high_enable = 1'b0;
        word_enable = 1'b1;
        word_data = 16'hfedc;
        tick();
        check_value(32'h1234_fedc);
        word_enable = 1'b0;
    endtask

    `include "tb/cpu/core/register_file/rf_register_checks.svh"
endmodule
