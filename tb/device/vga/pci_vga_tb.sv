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
//  File       : pci_vga_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking PCI VGA register and memory transactions.
// ----------------------------------------------------------------------------
//  Description:
//  A delayed external memory model checks PCI BAR relocation, legacy indexed
//  I/O, chain-four memory, banked VBE access and framebuffer clearing. All
//  requests follow the ready handshake.
// ============================================================================

`timescale 1ns/1ps
module pci_vga_tb;
    localparam int LP_BYTES = 262144; //  bytes
    logic clk, rst_n;
    logic cfg_select, cfg_write;
    logic [5: 0] cfg_reg;
    logic [3: 0] cfg_be;
    logic [31: 0] cfg_wdata, cfg_rdata;
    logic io_valid, io_write, io_ready;
    logic [15: 0] io_addr, io_wdata, io_rdata;
    logic [1: 0] io_be;
    logic mem_valid, mem_write, mem_ready;
    logic [31: 0] mem_addr;
    logic [7: 0] mem_wdata, mem_rdata;
    logic vram_valid, vram_write, vram_ready;
    logic [31: 0] vram_addr, vram_wdata, vram_rdata;
    logic [3: 0] vram_be;
    logic [31: 0] memory [0:LP_BYTES / 4 - 1];
    logic [1: 0] delay_count;
    logic [7: 0] byte_result;
    logic [15: 0] io_result;

    pci_vga #(.P_VRAM_BYTES (LP_BYTES)) dut (
        .i_cfg_select     (cfg_select),
        .i_cfg_write      (cfg_write),
        .i_cfg_reg        (cfg_reg),
        .i_cfg_be         (cfg_be),
        .i_cfg_wdata      (cfg_wdata),
        .o_cfg_rdata      (cfg_rdata),
        .i_io_valid       (io_valid),
        .i_io_write       (io_write),
        .i_io_addr        (io_addr),
        .i_io_be          (io_be),
        .i_io_wdata       (io_wdata),
        .o_io_ready       (io_ready),
        .o_io_rdata       (io_rdata),
        .i_mem_valid      (mem_valid),
        .i_mem_write      (mem_write),
        .i_mem_addr       (mem_addr),
        .i_mem_wdata      (mem_wdata),
        .o_mem_ready      (mem_ready),
        .o_mem_rdata      (mem_rdata),
        .o_legacy_write   (),
        .o_legacy_addr    (),
        .o_legacy_wdata   (),
        .o_lfb_base       (),
        .o_rom_base       (),
        .o_rom_enable     (),
        .o_bank           (),
        .o_command        (),
        .o_vram_valid     (vram_valid),
        .o_vram_write     (vram_write),
        .o_vram_addr      (vram_addr),
        .o_vram_wdata     (vram_wdata),
        .o_vram_be        (vram_be),
        .i_vram_ready     (vram_ready),
        .i_vram_rdata     (vram_rdata),
        .i_hblank         (1'b0),
        .i_vretrace       (1'b0),
        .i_palette_index  (8'h00),
        .o_palette_rgb    (),
        .o_vbe_enabled    (),
        .o_xres           (),
        .o_yres           (),
        .o_bpp            (),
        .o_x_offset       (),
        .o_y_offset       (),
        .o_pitch          (),
        .i_palette_clk    (clk),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    assign vram_ready = vram_valid && delay_count == 2'd2;
    assign vram_rdata = memory[vram_addr[17: 2]];
    always #5 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n || !vram_valid || vram_ready)
            delay_count <= 2'd0;
        else
            delay_count <= delay_count + 1'b1;
        if (vram_ready && vram_write) begin
            if (vram_addr >= LP_BYTES || vram_addr[1: 0] != 0)
                $fatal(1, "FAIL VRAM address %h", vram_addr);
            for (int lane = 0; lane < 4; lane++)
                if (vram_be[lane])
                    memory[vram_addr[17: 2]][lane * 8 +: 8] <= vram_wdata[lane * 8 +: 8];
        end
    end

    task automatic cfg_write_word(input logic [5: 0] reg_index, input logic [31: 0] data);
        @(negedge clk);
        cfg_select = 1'b1;
        cfg_write = 1'b1;
        cfg_reg = reg_index;
        cfg_wdata = data;
        cfg_be = 4'hF;
        @(negedge clk);
        cfg_select = 1'b0;
        cfg_write = 1'b0;
    endtask

    task automatic io_access(input bit write_en, input logic [15: 0] addr,
                             input logic [1: 0] be, input logic [15: 0] data,
                             output logic [15: 0] result);
        @(negedge clk);
        io_valid = 1'b1;
        io_write = write_en;
        io_addr = addr;
        io_be = be;
        io_wdata = data;
        do @(negedge clk); while (!io_ready);
        result = io_rdata;
        @(posedge clk);
        @(negedge clk);
        io_valid = 1'b0;
    endtask

    task automatic mem_access(input bit write_en, input logic [31: 0] addr,
                              input logic [7: 0] data, output logic [7: 0] result);
        @(negedge clk);
        mem_valid = 1'b1;
        mem_write = write_en;
        mem_addr = addr;
        mem_wdata = data;
        do @(negedge clk); while (!mem_ready);
        result = mem_rdata;
        @(posedge clk);
        @(negedge clk);
        mem_valid = 1'b0;
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        cfg_select = 1'b0;
        cfg_write = 1'b0;
        cfg_reg = '0;
        cfg_be = '0;
        cfg_wdata = '0;
        io_valid = 1'b0;
        io_write = 1'b0;
        io_addr = '0;
        io_be = '0;
        io_wdata = '0;
        mem_valid = 1'b0;
        mem_write = 1'b0;
        mem_addr = '0;
        mem_wdata = '0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        cfg_write_word(6'h04, 32'hFFFF_FFFF);
        cfg_select = 1'b1;
        cfg_reg = 6'h04;
        #1;
        if (cfg_rdata !== 32'hFFFC_0008)
            $fatal(1, "FAIL BAR size %h", cfg_rdata);
        cfg_select = 1'b0;
        cfg_write_word(6'h04, 32'hE400_0000);
        cfg_write_word(6'h01, 32'h0000_0003);
        io_access(1'b1, 16'h03C4, 2'b11, 16'h0804, io_result);
        io_access(1'b1, 16'h03C4, 2'b11, 16'h0F02, io_result);
        io_access(1'b1, 16'h03CE, 2'b11, 16'h0506, io_result);
        io_access(1'b1, 16'h03CE, 2'b11, 16'hFF08, io_result);
        mem_access(1'b1, 32'h000A_0005, 8'hA5, byte_result);
        mem_access(1'b0, 32'h000A_0005, 8'h00, byte_result);
        if (byte_result !== 8'hA5)
            $fatal(1, "FAIL chain four read %h", byte_result);
        if (memory[1][15: 8] !== 8'hA5)
            $fatal(1, "FAIL chain four layout");
        io_access(1'b1, 16'h01CE, 2'b11, 16'd4, io_result);
        io_access(1'b1, 16'h01CF, 2'b11, 16'h0081, io_result);
        mem_access(1'b1, 32'hE400_000B, 8'h7E, byte_result);
        mem_access(1'b0, 32'hE400_000B, 8'h00, byte_result);
        if (byte_result !== 8'h7E)
            $fatal(1, "FAIL LFB read %h", byte_result);
        io_access(1'b1, 16'h01CE, 2'b11, 16'd5, io_result);
        io_access(1'b1, 16'h01CF, 2'b11, 16'd2, io_result);
        mem_access(1'b1, 32'h000A_0003, 8'hC3, byte_result);
        mem_access(1'b0, 32'hE402_0003, 8'h00, byte_result);
        if (byte_result !== 8'hC3)
            $fatal(1, "FAIL bank mapping %h", byte_result);
        cfg_write_word(6'h04, 32'hD000_0000);
        mem_access(1'b0, 32'hE400_000B, 8'h00, byte_result);
        if (byte_result !== 8'hFF)
            $fatal(1, "FAIL old BAR still active");
        mem_access(1'b0, 32'hD000_000B, 8'h00, byte_result);
        if (byte_result !== 8'h7E)
            $fatal(1, "FAIL relocated BAR %h", byte_result);
        io_access(1'b1, 16'h01CE, 2'b11, 16'd4, io_result);
        io_access(1'b1, 16'h01CF, 2'b11, 16'h0000, io_result);
        io_access(1'b1, 16'h01CF, 2'b11, 16'h0001, io_result);
        if (memory[2] !== 32'h0000_0000 || memory[32'h8000] !== 32'h0000_0000)
            $fatal(1, "FAIL VRAM clear");
        $display("PASS pci_vga_tb");
        $finish;
    end

    initial begin
        repeat (2000000) @(posedge clk);
        $fatal(1, "FAIL PCI VGA timeout");
    end
endmodule
