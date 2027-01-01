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
//  File       : ide_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Connects the ATA controller to the disk backend.
// ----------------------------------------------------------------------------
//  Description:
//  The ATA controller handles CPU, DMA and interrupt transactions. The disk
//  backend provides synchronous BRAM or a sector handshake for SDIO. The
//  wrapper forwards the SDIO PHY signals and shares the controller clock and
//  reset.
// ============================================================================

module ide_controller #(
    parameter int P_SECTOR_BYTES  = 512, // Sector bytes
    parameter int P_SECTOR_COUNT  = 2048, // Number of sector entries
    parameter bit P_USE_SDIO_DISK = 1'b0, // Selects the SDIO disk interface
    parameter bit P_ENABLE_DMA    = 1'b0, // Enables DMA support
    parameter int P_CLK_HZ        = 50_000_000 // Clock frequency in Hz
) (
    input  logic         i_cs_n, // Chip select (active-low)
    input  logic         i_rd_n, // Read (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic [15: 0] i_addr, // Address
    input  logic [15: 0] i_wdata, // Write data
    output logic [15: 0] o_rdata, // Read data
    output logic         o_ide_controller_phy_sdio_clk, // SDIO clock
    output logic         o_ide_controller_phy_sdio_cmd_out, // SDIO command out
    output logic         o_ide_controller_phy_sdio_cmd_oe, // SDIO command output enable
    input  logic         i_ide_controller_phy_sdio_cmd_in, // SDIO command in
    output logic [3: 0]  o_ide_controller_phy_sdio_dat_out, // SDIO data out
    output logic         o_ide_controller_phy_sdio_dat_oe, // SDIO data output enable
    input  logic [3: 0]  i_ide_controller_phy_sdio_dat_in, // SDIO data in
    output logic         o_irq, // Interrupt
    output logic         o_command_busy, // Indicates command is busy
    output logic         o_dma_request, // DMA request
    output logic         o_dma_error, // DMA error
    output logic         o_dma_to_memory, // DMA to memory
    output logic [23: 0] o_dma_bytes, // Number of bytes for DMA
    output logic         o_dma_disk_valid, // Indicates a valid DMA disk transfer
    output logic [15: 0] o_dma_disk_word, // DMA disk word
    input  logic         i_dma_disk_ready, // Indicates readiness for DMA disk
    input  logic         i_dma_memory_valid, // Indicates a valid DMA memory transfer
    input  logic [15: 0] i_dma_memory_word, // DMA memory word
    output logic         o_dma_memory_ready, // Indicates readiness for DMA memory
    input  logic         i_dma_fault, // DMA fault
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    logic [31: 0]  disk_raddr;
    logic [7: 0]   disk_rdata;
    logic [7: 0]   disk_rdata_next;
    logic [31: 0]  disk_waddr;
    logic [7: 0]   disk_wdata;
    logic [7: 0]   disk_wdata_hi;
    logic          disk_we;
    logic          disk_we_hi;
    logic          disk_sector_req;
    logic          disk_sector_write;
    logic          disk_sector_ready;
    logic          disk_sector_error;

    ata_controller #(
        .P_SECTOR_BYTES  (P_SECTOR_BYTES),
        .P_SECTOR_COUNT  (P_SECTOR_COUNT),
        .P_USE_SDIO_DISK (P_USE_SDIO_DISK),
        .P_ENABLE_DMA    (P_ENABLE_DMA)
    ) u_ata (
        .i_cs_n              (i_cs_n),
        .i_rd_n              (i_rd_n),
        .i_wr_n              (i_wr_n),
        .i_addr              (i_addr),
        .i_wdata             (i_wdata),
        .o_rdata             (o_rdata),
        .o_irq               (o_irq),
        .o_command_busy      (o_command_busy),
        .o_dma_request       (o_dma_request),
        .o_dma_error         (o_dma_error),
        .o_dma_to_memory     (o_dma_to_memory),
        .o_dma_bytes         (o_dma_bytes),
        .o_dma_disk_valid    (o_dma_disk_valid),
        .o_dma_disk_word     (o_dma_disk_word),
        .i_dma_disk_ready    (i_dma_disk_ready),
        .i_dma_memory_valid  (i_dma_memory_valid),
        .i_dma_memory_word   (i_dma_memory_word),
        .o_dma_memory_ready  (o_dma_memory_ready),
        .i_dma_fault         (i_dma_fault),
        .o_disk_raddr        (disk_raddr),
        .i_disk_rdata        (disk_rdata),
        .i_disk_rdata_next   (disk_rdata_next),
        .o_disk_waddr        (disk_waddr),
        .o_disk_wdata        (disk_wdata),
        .o_disk_wdata_hi     (disk_wdata_hi),
        .o_disk_we           (disk_we),
        .o_disk_we_hi        (disk_we_hi),
        .o_disk_sector_req   (disk_sector_req),
        .o_disk_sector_write (disk_sector_write),
        .i_disk_sector_ready (disk_sector_ready),
        .i_disk_sector_error (disk_sector_error),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    sdcard_controller #(
        .P_BYTE_DEPTH    (P_SECTOR_BYTES * P_SECTOR_COUNT),
        .P_USE_SDIO_DISK (P_USE_SDIO_DISK),
        .P_CLK_HZ        (P_CLK_HZ)
    ) u_disk (
        .i_disk_raddr                    (disk_raddr),
        .o_disk_rdata                    (disk_rdata),
        .o_disk_rdata_next               (disk_rdata_next),
        .i_disk_waddr                    (disk_waddr),
        .i_disk_wdata                    (disk_wdata),
        .i_disk_wdata_hi                 (disk_wdata_hi),
        .i_disk_we                       (disk_we),
        .i_disk_we_hi                    (disk_we_hi),
        .i_disk_sector_req               (disk_sector_req),
        .i_disk_sector_write             (disk_sector_write),
        .o_disk_sector_ready             (disk_sector_ready),
        .o_disk_sector_error             (disk_sector_error),
        .o_sdcard_controller_phy_clk     (o_ide_controller_phy_sdio_clk),
        .o_sdcard_controller_phy_cmd_out (o_ide_controller_phy_sdio_cmd_out),
        .o_sdcard_controller_phy_cmd_oe  (o_ide_controller_phy_sdio_cmd_oe),
        .i_sdcard_controller_phy_cmd_in  (i_ide_controller_phy_sdio_cmd_in),
        .o_sdcard_controller_phy_dat_out (o_ide_controller_phy_sdio_dat_out),
        .o_sdcard_controller_phy_dat_oe  (o_ide_controller_phy_sdio_dat_oe),
        .i_sdcard_controller_phy_dat_in  (i_ide_controller_phy_sdio_dat_in),
        .clk                             (clk),
        .rst_n                           (rst_n)
    );
endmodule
