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
//  File       : pci_vga_display_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI VGA display pipeline test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks indexed pixel output through the DAC and scanout using independent
//  memory and pixel clocks.
// ============================================================================

`timescale 1ns/1ps
module pci_vga_display_tb;
    logic mem_clk, pixel_clk, rst_n;
    logic cfg_select, cfg_write, io_valid, io_write;
    logic [5: 0] cfg_reg;
    logic [3: 0] cfg_be;
    logic [31: 0] cfg_wdata, cfg_rdata;
    logic [15: 0] io_addr, io_wdata, io_rdata;
    logic [1: 0] io_be;
    logic io_ready, vram_valid, vram_write;
    logic [31: 0] vram_addr, vram_wdata;
    logic [3: 0] vram_be;
    logic [23: 0] rgb;
    logic hsync, vsync, underflow;
    logic [23: 0] observed;

    pci_vga_display #(.P_VRAM_BYTES (4194304)) dut (
        .i_cfg_select (cfg_select),
        .i_cfg_write  (cfg_write),
        .i_cfg_reg    (cfg_reg),
        .i_cfg_be     (cfg_be),
        .i_cfg_wdata  (cfg_wdata),
        .o_cfg_rdata  (cfg_rdata),
        .i_io_valid   (io_valid),
        .i_io_write   (io_write),
        .i_io_addr    (io_addr),
        .i_io_be      (io_be),
        .i_io_wdata   (io_wdata),
        .o_io_ready   (io_ready),
        .o_io_rdata   (io_rdata),
        .i_mem_valid  (1'b0),
        .i_mem_write  (1'b0),
        .i_mem_addr   (32'd0),
        .i_mem_wdata  (8'd0),
        .o_mem_ready  (),
        .o_mem_rdata  (),
        .o_vbe_enabled    (),
        .o_legacy_write   (),
        .o_legacy_addr    (),
        .o_legacy_wdata   (),
        .o_lfb_base       (),
        .o_rom_base       (),
        .o_rom_enable     (),
        .o_bank           (),
        .o_command        (),
        .o_vram_valid (vram_valid),
        .o_vram_write (vram_write),
        .o_vram_addr  (vram_addr),
        .o_vram_wdata (vram_wdata),
        .o_vram_be    (vram_be),
        .i_vram_ready (1'b1),
        .i_vram_rdata (32'h0505_0505),
        .o_rgb        (rgb),
        .o_hsync      (hsync),
        .o_vsync      (vsync),
        .o_underflow  (underflow),
        .i_mem_clk    (mem_clk),
        .i_mem_rst_n  (rst_n),
        .i_pixel_clk  (pixel_clk),
        .i_pixel_rst_n (rst_n)
    );
    always #2 mem_clk = !mem_clk;
    always #5 pixel_clk = !pixel_clk;

    task automatic write_io(input logic [15: 0] addr, input logic [1: 0] be, input logic [15: 0] data);
        @(negedge mem_clk);
        io_valid = 1'b1;
        io_write = 1'b1;
        io_addr = addr;
        io_be = be;
        io_wdata = data;
        do @(negedge mem_clk); while (!io_ready);
        @(posedge mem_clk);
        @(negedge mem_clk);
        io_valid = 1'b0;
    endtask

    initial begin
        mem_clk = 1'b0;
        pixel_clk = 1'b0;
        rst_n = 1'b0;
        cfg_select = 1'b0;
        cfg_write = 1'b0;
        cfg_reg = 6'd0;
        cfg_be = 4'd0;
        cfg_wdata = 32'd0;
        io_valid = 1'b0;
        io_write = 1'b0;
        io_addr = 16'd0;
        io_be = 2'd0;
        io_wdata = 16'd0;
        repeat (5) @(negedge mem_clk);
        rst_n = 1'b1;
        @(negedge mem_clk);
        cfg_select = 1'b1;
        cfg_write = 1'b1;
        cfg_reg = 6'h01;
        cfg_be = 4'hF;
        cfg_wdata = 32'd3;
        @(negedge mem_clk);
        cfg_select = 1'b0;
        cfg_write = 1'b0;
        write_io(16'h03C8, 2'b01, 16'd5);
        write_io(16'h03C9, 2'b01, 16'd63);
        write_io(16'h03C9, 2'b01, 16'd0);
        write_io(16'h03C9, 2'b01, 16'd0);
        write_io(16'h01CE, 2'b11, 16'd1);
        write_io(16'h01CF, 2'b11, 16'd640);
        write_io(16'h01CE, 2'b11, 16'd2);
        write_io(16'h01CF, 2'b11, 16'd480);
        write_io(16'h01CE, 2'b11, 16'd4);
        do @(negedge pixel_clk); while (!(dut.y == 10'd479 && dut.x == 11'd700));
        write_io(16'h01CF, 2'b11, 16'h00C1);
        do @(negedge pixel_clk); while (!(dut.y == 10'd1 && dut.x == 11'd20));
        observed = rgb;
        if (observed !== 24'hFF0000)
            $fatal(1, "FAIL indexed pixel %h", observed);
        if (underflow)
            $fatal(1, "FAIL scanout underflow");
        $display("PASS pci_vga_display_tb");
        $finish;
    end

    initial begin
        repeat (1000000) @(posedge pixel_clk);
        $fatal(1, "FAIL display timeout");
    end
endmodule
