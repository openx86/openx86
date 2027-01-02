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
//  File       : rf_x86_eflags_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:50 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking unit testbench for rf_x86_eflags (architectural state
//  register slice) that verifies reset defaults, per-bit write-enable gating
//  and register read views.
// ----------------------------------------------------------------------------
//  Description:
//  Verify rf_x86_eflags reset, write enable, and register views.
// ============================================================================
`timescale 1ns/1ns

module rf_x86_eflags_tb;
    localparam int LP_WIDTH = 32; // Width of the value under test in bits
    localparam logic [LP_WIDTH-1: 0] LP_RESET = '0; // Reset constant
    logic clk;
    logic rst_n;
    logic write_enable;
    logic [LP_WIDTH-1: 0] write_data;
    logic [LP_WIDTH-1: 0] read_data;
    logic [15: 0] flags_view;
    logic [ 1: 0] iopl;
    logic [11: 0] flag_bits;
    rf_x86_eflags dut (
        .i_write_enable (write_enable),
        .i_write_data   (write_data),
        .o_EFLAGS       (read_data),
        .o_FLAGS        (flags_view),
        .o_CF           (flag_bits[0]),
        .o_PF           (flag_bits[1]),
        .o_AF           (flag_bits[2]),
        .o_ZF           (flag_bits[3]),
        .o_SF           (flag_bits[4]),
        .o_TF           (flag_bits[5]),
        .o_IF           (flag_bits[6]),
        .o_DF           (flag_bits[7]),
        .o_OF           (flag_bits[8]),
        .o_IOPL         (iopl),
        .o_NT           (flag_bits[9]),
        .o_RF           (flag_bits[10]),
        .o_VM           (flag_bits[11]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic check_views(input logic [LP_WIDTH-1: 0] expected);
        if (flags_view !== expected[15: 0] || iopl !== expected[13: 12] ||
            flag_bits !== {expected[17], expected[16], expected[14], expected[11], expected[10], expected[9], expected[8], expected[7], expected[6], expected[4], expected[2], expected[0]})
            $fatal(1, "FAIL %m EFLAGS views");
    endtask

    task automatic test_partial;
    endtask

    `include "tb/cpu/core/register_file/rf_register_checks.svh"
endmodule
