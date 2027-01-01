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
//  File       : register_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 17:11:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for register covering parameterized widths,
//  configurable reset values, write-enable gating and asynchronous reset.
// ----------------------------------------------------------------------------
//  Description:
//  register_tb module
// ============================================================================

`timescale 1ns/1ns

module register_tb;
    localparam int                       LP_WIDTH_A = 16; // Width of address in bits
    localparam logic [LP_WIDTH_A - 1: 0] LP_RESET_A = 16'h037F; // Reset address constant
    localparam int                       LP_WIDTH_B = 80; // Width of b in bits
    localparam logic [LP_WIDTH_B - 1: 0] LP_RESET_B = 80'hF000_0000_FFFF_0000_9B0F; // Reset b constant
    logic                                clk;
    logic                                rst_n;
    logic                                we_a;
    logic [LP_WIDTH_A - 1: 0]            wdata_a;
    logic [LP_WIDTH_A - 1: 0]            rdata_a;
    logic                                we_b;
    logic [LP_WIDTH_B - 1: 0]            wdata_b;
    logic [LP_WIDTH_B - 1: 0]            rdata_b;

    register #(
        .P_WIDTH       (LP_WIDTH_A),
        .P_RESET_VALUE (LP_RESET_A)
    ) u_register_a (
        .i_write_enable (we_a),
        .i_write_data   (wdata_a),
        .o_data         (rdata_a),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    register #(
        .P_WIDTH       (LP_WIDTH_B),
        .P_RESET_VALUE (LP_RESET_B)
    ) u_register_b (
        .i_write_enable (we_b),
        .i_write_data   (wdata_b),
        .o_data         (rdata_b),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic tick;
        #2 clk = 1'b1;
        #2 clk = 1'b0;
    endtask

    task automatic check_values(
        input logic [LP_WIDTH_A - 1: 0] expected_a,
        input logic [LP_WIDTH_B - 1: 0] expected_b
    );
        #1;
        if (rdata_a !== expected_a)
            $fatal(1, "FAIL %m got_a=%h expected_a=%h", rdata_a, expected_a);
        if (rdata_b !== expected_b)
            $fatal(1, "FAIL %m got_b=%h expected_b=%h", rdata_b, expected_b);
    endtask

    initial begin
        clk     = 1'b0;
        rst_n   = 1'b1;
        we_a    = 1'b0;
        wdata_a = '0;
        we_b    = 1'b0;
        wdata_b = '0;
        #1 rst_n = 1'b0;
        check_values(LP_RESET_A, LP_RESET_B);
        tick();
        rst_n = 1'b1;

        we_a    = 1'b1;
        wdata_a = 16'hA55A;
        we_b    = 1'b1;
        wdata_b = 80'h1234_5678_9ABC_DEF0_1357;
        tick();
        check_values(16'hA55A, 80'h1234_5678_9ABC_DEF0_1357);

        we_a    = 1'b0;
        wdata_a = 16'hFFFF;
        we_b    = 1'b0;
        wdata_b = '1;
        tick();
        check_values(16'hA55A, 80'h1234_5678_9ABC_DEF0_1357);

        #1 rst_n = 1'b0;
        check_values(LP_RESET_A, LP_RESET_B);
        #1 rst_n = 1'b1;

        we_a    = 1'b1;
        wdata_a = '0;
        we_b    = 1'b1;
        wdata_b = '0;
        tick();
        check_values('0, '0);
        we_a = 1'b0;
        we_b = 1'b0;
        $display("%m PASS");
        $finish;
    end
endmodule
