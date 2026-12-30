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
//  File       : ata_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  ATA backend handshake verification.
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking simulation of the ata_controller interface.
// ============================================================================

`timescale 1ns/1ps

module ata_controller_tb;

    logic clk;
    logic rst_n;
    logic cs_n;
    logic rd_n;
    logic wr_n;
    logic [15: 0] addr;
    logic [15: 0] wdata;
    logic sector_req;
    logic sector_write;
    logic sector_ready;
    logic sector_error;
    logic busy;
    logic dma_error;
    logic [15: 0] rdata;
    logic [31: 0] disk_raddr;

    always #5 clk = ~clk;

    ata_controller #(
        .P_SECTOR_COUNT  (2880),
        .P_USE_SDIO_DISK (1'b1)
    ) dut (
        .i_cs_n                (cs_n),
        .i_rd_n                (rd_n),
        .i_wr_n                (wr_n),
        .i_addr                (addr),
        .i_wdata               (wdata),
        .o_rdata               (rdata),
        .o_irq                 (),
        .o_command_busy        (busy),
        .o_dma_request         (),
        .o_dma_error           (dma_error),
        .o_dma_to_memory       (),
        .o_dma_bytes           (),
        .o_dma_disk_valid      (),
        .o_dma_disk_word       (),
        .i_dma_disk_ready      (1'b0),
        .i_dma_memory_valid    (1'b0),
        .i_dma_memory_word     (16'h0000),
        .o_dma_memory_ready    (),
        .i_dma_fault           (1'b0),
        .o_disk_raddr          (disk_raddr),
        .i_disk_rdata          (8'h00),
        .i_disk_rdata_next     (8'h00),
        .o_disk_waddr          (),
        .o_disk_wdata          (),
        .o_disk_wdata_hi       (),
        .o_disk_we             (),
        .o_disk_we_hi          (),
        .o_disk_sector_req     (sector_req),
        .o_disk_sector_write   (sector_write),
        .i_disk_sector_ready   (sector_ready),
        .i_disk_sector_error   (sector_error),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    task automatic write_port(input logic [15: 0] port, input logic [15: 0] value);
        @(negedge clk);
        addr = port;
        wdata = value;
        cs_n = 1'b0;
        wr_n = 1'b0;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
        @(negedge clk);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        cs_n = 1'b1;
        rd_n = 1'b1;
        wr_n = 1'b1;
        addr = '0;
        wdata = '0;
        sector_ready = 1'b0;
        sector_error = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        write_port(16'h01F6, 16'h00F0);
        @(negedge clk);
        addr = 16'h01F7;
        cs_n = 1'b0;
        rd_n = 1'b0;
        #1;
        if (rdata != 16'h0000)
            $fatal(1, "Absent slave status must be zero");
        addr = 16'h03F6;
        #1;
        if (rdata != 16'h0000)
            $fatal(1, "Absent slave alternate status must be zero");
        cs_n = 1'b1;
        rd_n = 1'b1;
        write_port(16'h01F6, 16'h00E0);
        write_port(16'h01F2, 16'h0001);
        write_port(16'h01F3, 16'h0001);
        write_port(16'h01F6, 16'h00E0);
        write_port(16'h01F7, 16'h0020);
        if (!sector_req || sector_write || !busy)
            $fatal(1, "Read request missing");
        repeat (3) @(negedge clk);
        if (!sector_req)
            $fatal(1, "Read request dropped before ready");
        sector_ready = 1'b1;
        @(negedge clk);
        sector_ready = 1'b0;
        if (sector_req || !busy)
            $fatal(1, "Read did not enter data transfer");
        rst_n = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        write_port(16'h01F7, 16'h0020);
        if (!sector_req)
            $fatal(1, "Second read request missing");
        sector_error = 1'b1;
        @(negedge clk);
        sector_error = 1'b0;
        if (busy || !dma_error)
            $fatal(1, "Backend error was not reported");
        rst_n = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        write_port(16'h01F2, 16'h0001);
        write_port(16'h01F3, 16'h0002);
        write_port(16'h01F4, 16'h0001);
        write_port(16'h01F5, 16'h0000);
        write_port(16'h01F6, 16'h00A1);
        write_port(16'h01F7, 16'h0020);
        if (!sector_req || disk_raddr != 32'd28160)
            $fatal(1, "CHS read address mismatch: %0d", disk_raddr);
        $display("PASS ata_controller_tb");
        $finish;
    end

endmodule
