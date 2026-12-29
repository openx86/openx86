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
//  File       : vga_plane_datapath_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA plane data operation test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks latch reads, color comparison, all four write modes, logical
//  operations and chain four selection.
// ============================================================================
`timescale 1ns/1ps
module vga_plane_datapath_tb;

    logic clk;
    logic rst_n;
    logic read_latch;
    logic [31: 0] planes;
    logic chain4;
    logic [1: 0] plane_select;
    logic read_mode;
    logic [1: 0] write_mode;
    logic [3: 0] plane_mask;
    logic [3: 0] set_reset;
    logic [3: 0] set_enable;
    logic [3: 0] color_compare;
    logic [3: 0] color_care;
    logic [2: 0] rotate;
    logic [1: 0] logic_op;
    logic [7: 0] bit_mask;
    logic [7: 0] wdata;
    logic [7: 0] rdata;
    logic [31: 0] plane_wdata;
    logic [3: 0] write_planes;

    always #5 clk = ~clk;

    vga_plane_datapath dut (
        .i_read_latch    (read_latch),
        .i_plane_data    (planes),
        .i_chain4        (chain4),
        .i_plane_select  (plane_select),
        .i_read_mode     (read_mode),
        .i_write_mode    (write_mode),
        .i_plane_mask    (plane_mask),
        .i_set_reset     (set_reset),
        .i_set_enable    (set_enable),
        .i_color_compare (color_compare),
        .i_color_care    (color_care),
        .i_rotate        (rotate),
        .i_logic_op      (logic_op),
        .i_bit_mask      (bit_mask),
        .i_wdata         (wdata),
        .o_rdata         (rdata),
        .o_wdata         (plane_wdata),
        .o_write_planes  (write_planes),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    task automatic check_write(input logic [31: 0] expected);
        #1;
        if (plane_wdata !== expected)
            $fatal(1, "FAIL write mode %d expected %h got %h", write_mode, expected, plane_wdata);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        read_latch = 1'b0;
        planes = 32'hAA55_0FF0;
        chain4 = 1'b0;
        plane_select = 2'd2;
        read_mode = 1'b0;
        write_mode = 2'd0;
        plane_mask = 4'hF;
        set_reset = 4'h0;
        set_enable = 4'h0;
        color_compare = 4'h5;
        color_care = 4'h5;
        rotate = 3'd0;
        logic_op = 2'd0;
        bit_mask = 8'hFF;
        wdata = 8'h0F;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        read_latch = 1'b1;
        @(negedge clk);
        read_latch = 1'b0;
        #1;
        if (rdata !== 8'h55)
            $fatal(1, "FAIL read mode zero");
        read_mode = 1'b1;
        #1;
        if (rdata !== 8'h50)
            $fatal(1, "FAIL read mode one %h", rdata);
        read_mode = 1'b0;
        bit_mask = 8'h0F;
        check_write(32'hAF5F_0FFF);
        bit_mask = 8'hFF;
        logic_op = 2'd3;
        check_write(32'hA55A_00FF);
        logic_op = 2'd0;
        write_mode = 2'd1;
        check_write(32'hAA55_0FF0);
        write_mode = 2'd2;
        wdata = 8'h05;
        check_write(32'h00FF_00FF);
        write_mode = 2'd3;
        set_reset = 4'hA;
        rotate = 3'd4;
        wdata = 8'hF0;
        check_write(32'hAF50_0FF0);
        chain4 = 1'b1;
        plane_select = 2'd2;
        plane_mask = 4'hF;
        check_write(32'hF0F0_F0F0);
        if (write_planes !== 4'h4 || rdata !== 8'h55)
            $fatal(1, "FAIL chain four");
        $display("vga_plane_datapath_tb PASS");
        $finish;
    end
endmodule
