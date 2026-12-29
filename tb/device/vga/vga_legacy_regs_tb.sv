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
//  File       : vga_legacy_regs_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA register interface test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks color port selection, indexed registers, CRTC protection, attribute
//  phase and DAC reads and writes.
// ============================================================================
`timescale 1ns/1ps
module vga_legacy_regs_tb;

    logic clk;
    logic rst_n;
    logic valid;
    logic wr;
    logic [15: 0] addr;
    logic [7: 0] wdata;
    logic hblank;
    logic vretrace;
    logic [7: 0] palette_index;
    logic ready;
    logic [7: 0] rdata;
    logic [39: 0] seq;
    logic [71: 0] gc;
    logic [199: 0] crtc;
    logic [167: 0] attr;
    logic [7: 0] misc;
    logic [7: 0] dac_mask;
    logic [17: 0] rgb;
    logic display_enable;
    logic [7: 0] result;

    always #5 clk = ~clk;

    vga_legacy_regs dut (
        .i_valid          (valid),
        .i_write          (wr),
        .i_addr           (addr),
        .i_wdata          (wdata),
        .i_hblank         (hblank),
        .i_vretrace       (vretrace),
        .i_palette_index  (palette_index),
        .o_ready          (ready),
        .o_rdata          (rdata),
        .o_seq            (seq),
        .o_gc             (gc),
        .o_crtc           (crtc),
        .o_attr           (attr),
        .o_misc           (misc),
        .o_dac_mask       (dac_mask),
        .o_palette_rgb    (rgb),
        .o_display_enable (display_enable),
        .i_palette_clk (clk),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    task automatic write_port(input logic [15: 0] port_num, input logic [7: 0] data);
        @(negedge clk);
        valid = 1'b1;
        wr = 1'b1;
        addr = port_num;
        wdata = data;
        @(negedge clk);
        valid = 1'b0;
    endtask

    task automatic read_port(input logic [15: 0] port_num, output logic [7: 0] data);
        @(negedge clk);
        valid = 1'b1;
        wr = 1'b0;
        addr = port_num;
        #1;
        while (!ready) begin
            @(negedge clk);
            #1;
        end
        data = rdata;
        @(negedge clk);
        valid = 1'b0;
    endtask

    task automatic check(input logic [7: 0] actual, input logic [7: 0] expected);
        if (actual !== expected)
            $fatal(1, "FAIL expected %h got %h", expected, actual);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        valid = 1'b0;
        wr = 1'b0;
        addr = 16'h0;
        wdata = 8'h0;
        hblank = 1'b1;
        vretrace = 1'b1;
        palette_index = 8'h12;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        write_port(16'h03C2, 8'h01);
        read_port(16'h03DA, result);
        check(result, 8'h09);
        read_port(16'h03BA, result);
        check(result, 8'hFF);
        write_port(16'h03C4, 8'h02);
        write_port(16'h03C5, 8'h0F);
        read_port(16'h03C5, result);
        check(result, 8'h0F);
        write_port(16'h03CE, 8'h08);
        write_port(16'h03CF, 8'hA5);
        check(gc[71: 64], 8'hA5);
        write_port(16'h03D4, 8'h11);
        write_port(16'h03D5, 8'h80);
        write_port(16'h03D4, 8'h00);
        write_port(16'h03D5, 8'h55);
        read_port(16'h03D5, result);
        check(result, 8'h00);
        write_port(16'h03D4, 8'h11);
        write_port(16'h03D5, 8'h00);
        write_port(16'h03D4, 8'h00);
        write_port(16'h03D5, 8'h55);
        read_port(16'h03D5, result);
        check(result, 8'h55);
        write_port(16'h03C0, 8'h23);
        write_port(16'h03C0, 8'h17);
        read_port(16'h03C1, result);
        check(result, 8'h17);
        write_port(16'h03C0, 8'h24);
        read_port(16'h03DA, result);
        write_port(16'h03C0, 8'h25);
        write_port(16'h03C0, 8'h2A);
        check(attr[47: 40], 8'h2A);
        if (!display_enable)
            $fatal(1, "FAIL display enable");
        write_port(16'h03C8, 8'h12);
        write_port(16'h03C9, 8'h11);
        write_port(16'h03C9, 8'h22);
        write_port(16'h03C9, 8'h33);
        repeat (2) @(negedge clk);
        if (rgb !== {6'h11, 6'h22, 6'h33})
            $fatal(1, "FAIL palette output %h", rgb);
        write_port(16'h03C7, 8'h12);
        read_port(16'h03C9, result);
        check(result, 8'h11);
        read_port(16'h03C9, result);
        check(result, 8'h22);
        read_port(16'h03C9, result);
        check(result, 8'h33);
        $display("vga_legacy_regs_tb PASS");
        $finish;
    end
endmodule
