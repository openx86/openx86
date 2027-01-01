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
//  File       : soc_chipset.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:08 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PC chipset and PCI/IDE/VGA integration for the OpenX86 SoC.
// ----------------------------------------------------------------------------
//  Description:
//  Connects the CPU bus fabric to legacy I/O devices, the interrupt
//  controllers, PCI configuration and DMA, and the PCI VGA display. Exposes
//  memory/ROM and legacy VGA buses to their controllers, and routes physical
//  PS/2 and SDIO signals directly to the appropriate device. Device accesses
//  preserve the completion and backpressure protocol of bus_controller.
// ============================================================================

module soc_chipset #(
    parameter bit P_USE_SDIO_DISK     = 1'b0, // Selects the SDIO disk interface
    parameter bit P_USE_PS2_PHY       = 1'b1, // Selects the use ps2 phy option
    parameter int P_CLK_HZ            = 50_000_000, // Clock frequency in Hz
    parameter int P_PS2_CLK_HZ        = P_CLK_HZ, // PS/2 clock frequency in Hz
    parameter int P_RTC_CLK_HZ        = P_CLK_HZ, // RTC clock frequency in Hz
    parameter int P_DISK_SECTOR_COUNT = 2880, // Number of disk sectors
    parameter int P_PIT_TICK_DIV      = (P_CLK_HZ < 1_193_182) ? 1 : (P_CLK_HZ + 596_591) / 1_193_182, // Clock division factor for PIT tick
    parameter bit P_ENABLE_PCI_VGA    = 1'b1 // Enables PCI VGA support
) (
    // =========================
    // CPU bus interface
    // =========================
    input  logic [31: 0] i_bus_address, // Bus address
    input  logic [31: 0] i_bus_data_write, // Bus write data
    output logic [31: 0] o_bus_data_read, // Bus read data
    input  logic         i_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_write_enable, // Enables bus write
    input  logic         i_bus_io_access, // Bus I/O access
    input  logic [3: 0]  i_bus_be_n, // Bus byte enable (active-low)
    output logic         o_bus_ready, // Indicates readiness for bus
    output logic         o_bus_busy, // Indicates bus is busy
    // =========================
    // BIOS ROM interface
    // =========================
    input  logic [31: 0] i_bios_rdata, // BIOS read data
    input  logic         i_bios_ready, // Indicates readiness for BIOS
    output logic [16: 0] o_bios_addr, // BIOS address
    output logic         o_bios_req, // BIOS request
    output logic         o_bios_we, // BIOS write enable
    output logic [ 3: 0] o_bios_wstrb, // BIOS write byte strobes
    output logic [31: 0] o_bios_wdata, // BIOS write data
    // =========================
    // Extended BIOS ROM interface
    // =========================
    input  logic [31: 0] i_ext_bios_rdata, // External BIOS read data
    input  logic         i_ext_bios_ready, // Indicates readiness for external BIOS
    output logic [16: 0] o_ext_bios_addr, // External BIOS address
    output logic         o_ext_bios_req, // External BIOS request
    output logic         o_ext_bios_rom, // External BIOS ROM
    output logic         o_ext_bios_we, // External BIOS write enable
    output logic [3: 0]  o_ext_bios_wstrb, // External BIOS write byte strobes
    output logic [31: 0] o_ext_bios_wdata, // External BIOS write data
    // =========================
    // SDRAM interface
    // =========================
    input  logic [31: 0] i_sdram_rdata, // SDRAM read data
    input  logic         i_sdram_ready, // Indicates readiness for SDRAM
    input  logic         i_sdram_busy, // Indicates SDRAM is busy
    output logic         o_sdram_en, // Enables SDRAM
    output logic         o_sdram_we, // SDRAM write enable
    output logic [23: 0] o_sdram_addr_off, // SDRAM address offset
    output logic [31: 0] o_sdram_wdata, // SDRAM write data
    output logic [3: 0]  o_sdram_be_n, // SDRAM byte enable (active-low)
    // =========================
    // VGA VRAM interface
    // =========================
    output logic         o_vga_mem_en_w, // VGA memory enable write
    output logic         o_vga_mem_en_r, // VGA memory enable read
    output logic [19: 0] o_vga_mem_addr, // VGA memory address
    output logic [7: 0]  o_vga_mem_data_w, // VGA memory data write
    input  logic [7: 0]  i_vga_mem_data_r, // VGA memory data read
    // =========================
    // VGA I/O interface
    // =========================
    output logic         o_vga_io_en_w, // VGA I/O enable write
    output logic         o_vga_io_en_r, // VGA I/O enable read
    output logic [15: 0] o_vga_io_addr, // VGA I/O address
    output logic [7: 0]  o_vga_io_data_w, // VGA I/O data write
    input  logic [7: 0]  i_vga_io_data_r, // VGA I/O data read
    output logic         o_pci_vga_active, // PCI VGA active
    output logic [23: 0] o_soc_chipset_phy_pci_vga_rgb, // PCI VGA RGB
    output logic         o_soc_chipset_phy_pci_vga_hsync, // PCI VGA horizontal sync
    output logic         o_soc_chipset_phy_pci_vga_vsync, // PCI VGA vertical sync
    // =========================
    // PS2 keyboard/mouse interface
    // =========================
    output logic         o_soc_chipset_phy_ps2_kbd_clk_out, // PS/2 keyboard clock out
    output logic         o_soc_chipset_phy_ps2_kbd_clk_oe, // PS/2 keyboard clock output enable
    input  logic         i_soc_chipset_phy_ps2_kbd_clk_in, // PS/2 keyboard clock in
    output logic         o_soc_chipset_phy_ps2_kbd_dat_out, // PS/2 keyboard data out
    output logic         o_soc_chipset_phy_ps2_kbd_dat_oe, // PS/2 keyboard data output enable
    input  logic         i_soc_chipset_phy_ps2_kbd_dat_in, // PS/2 keyboard data in
    output logic         o_soc_chipset_phy_ps2_aux_clk_out, // PS/2 auxiliary clock out
    output logic         o_soc_chipset_phy_ps2_aux_clk_oe, // PS/2 auxiliary clock output enable
    input  logic         i_soc_chipset_phy_ps2_aux_clk_in, // PS/2 auxiliary clock in
    output logic         o_soc_chipset_phy_ps2_aux_dat_out, // PS/2 auxiliary data out
    output logic         o_soc_chipset_phy_ps2_aux_dat_oe, // PS/2 auxiliary data output enable
    input  logic         i_soc_chipset_phy_ps2_aux_dat_in, // PS/2 auxiliary data in
    // =========================
    // SDIO interface
    // =========================
    output logic         o_soc_chipset_phy_clk, // Clock
    output logic         o_soc_chipset_phy_cmd_o, // Command o
    output logic         o_soc_chipset_phy_cmd_oe, // Command output enable
    input  logic         i_soc_chipset_phy_cmd_i, // Command i
    output logic [3: 0]  o_soc_chipset_phy_dat_o, // Data o
    output logic         o_soc_chipset_phy_dat_oe, // Data output enable
    input  logic [3: 0]  i_soc_chipset_phy_dat_i, // Data i
    // =========================
    // Interrupt output
    // =========================
    output logic         o_pic_intr, // Pic interrupt
    input  logic         i_pic_inta, // Pic inta
    // =========================
    // NMI / board signals (speaker, fast reset from system port A)
    // =========================
    input  logic         i_nmi_ext, // Nmi external
    output logic         o_nmi, // Nmi
    output logic         o_speaker, // Speaker
    output logic         o_fast_reset, // Fast reset
    output logic [7: 0]  o_pic_inta_vector, // Pic inta vector
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    logic [23: 0] dev_ata_dma_bytes;
    logic dev_ata_dma_disk_ready;
    logic dev_ata_dma_disk_valid;
    logic [15: 0] dev_ata_dma_disk_word;
    logic dev_ata_dma_error;
    logic dev_ata_dma_fault;
    logic dev_ata_dma_memory_ready;
    logic dev_ata_dma_memory_valid;
    logic [15: 0] dev_ata_dma_memory_word;
    logic dev_ata_dma_request;
    logic dev_ata_dma_to_memory;
    logic [15: 0] dev_chip_io_addr;
    logic dev_chip_io_vld;
    logic dev_chip_io_we;
    logic dev_cs_com2_n;
    logic dev_cs_com3_n;
    logic dev_cs_com4_n;
    logic dev_cs_com_n;
    logic dev_cs_dma_n;
    logic dev_cs_ide_n;
    logic dev_cs_lpt2_n;
    logic dev_cs_lpt_n;
    logic dev_cs_pci_n;
    logic dev_cs_pic_m_n;
    logic dev_cs_pic_s_n;
    logic dev_cs_pit_n;
    logic dev_cs_ps2_n;
    logic dev_cs_rtc_n;
    logic dev_cs_sysport_n;
    logic [31: 0] dev_dma_master_addr;
    logic [ 7: 0] dev_dma_master_rdata;
    logic dev_dma_master_ready;
    logic dev_dma_master_valid;
    logic [ 7: 0] dev_dma_master_wdata;
    logic dev_dma_master_we;
    logic dev_ide_irq;
    logic [ 7: 0] dev_inta_vector_m;
    logic [ 7: 0] dev_inta_vector_s;
    logic dev_intr_m;
    logic dev_intr_s;
    logic [ 7: 0] dev_ir_m;
    logic dev_is_vga_io_access;
    logic [ 3: 0] dev_mux_be_act;
    logic dev_mux_valid;
    logic [31: 0] dev_mux_wdata;
    logic dev_mux_we;
    logic [23: 0] dev_pci_cfg_addr;
    logic [3: 0] dev_pci_cfg_be;
    logic [31: 0] dev_pci_cfg_rdata;
    logic dev_pci_cfg_valid;
    logic [31: 0] dev_pci_cfg_wdata;
    logic dev_pci_cfg_write;
    logic [31: 0] dev_pci_dma_addr;
    logic [3: 0] dev_pci_dma_be;
    logic dev_pci_dma_error;
    logic dev_pci_dma_ready;
    logic dev_pci_dma_valid;
    logic [31: 0] dev_pci_dma_wdata;
    logic dev_pci_dma_write;
    logic [15: 0] dev_pci_elcr;
    logic [15: 0] dev_pci_ide_addr;
    logic [191: 0] dev_pci_ide_bars;
    logic [3: 0] dev_pci_ide_bm_be;
    logic dev_pci_ide_bm_hit;
    logic [31: 0] dev_pci_ide_bm_rdata;
    logic dev_pci_ide_bm_select;
    logic [31: 0] dev_pci_ide_bm_wdata;
    logic dev_pci_ide_busy;
    logic [2: 0] dev_pci_ide_command;
    logic dev_pci_ide_native_irq;
    logic [31: 0] dev_pci_ide_raw_cfg;
    logic dev_pci_ide_select;
    logic dev_pic_cascade_selected;
    logic [ 7: 0] dev_pic_slave_ir_merged;
    logic dev_pit_out0;
    logic dev_pit_out2;
    logic dev_ps2_aux_irq;
    logic dev_ps2_kbd_irq;
    logic [ 7: 0] dev_r_com;
    logic [ 7: 0] dev_r_com2;
    logic [ 7: 0] dev_r_com3;
    logic [ 7: 0] dev_r_com4;
    logic [ 7: 0] dev_r_dma;
    logic [15: 0] dev_r_ide;
    logic [ 7: 0] dev_r_lpt;
    logic [ 7: 0] dev_r_lpt2;
    logic [31: 0] dev_r_pci;
    logic [ 7: 0] dev_r_pic_m;
    logic [ 7: 0] dev_r_pic_s;
    logic [ 7: 0] dev_r_pit;
    logic [ 7: 0] dev_r_ps2;
    logic [ 7: 0] dev_r_rtc;
    logic [ 7: 0] dev_r_sysport;
    logic dev_rd_com2_n;
    logic dev_rd_com3_n;
    logic dev_rd_com4_n;
    logic dev_rd_com_n;
    logic dev_rd_dma_n;
    logic dev_rd_ide_n;
    logic dev_rd_lpt2_n;
    logic dev_rd_lpt_n;
    logic dev_rd_pci_n;
    logic dev_rd_pic_m_n;
    logic dev_rd_pic_s_n;
    logic dev_rd_pit_n;
    logic dev_rd_ps2_n;
    logic dev_rd_rtc_n;
    logic dev_rd_sysport_n;
    logic dev_rtc_irq;
    logic dev_rtc_nmi_mask;
    logic dev_sysport_a20_en;
    logic [31: 0] dev_vga_addr;
    logic [15: 0] dev_vga_bank;
    logic [3: 0] dev_vga_be;
    logic [31: 0] dev_vga_cfg_rdata;
    logic dev_vga_cfg_select;
    logic [2: 0] dev_vga_command;
    logic [15: 0] dev_vga_io_rdata;
    logic dev_vga_io_ready;
    logic [15: 0] dev_vga_legacy_addr;
    logic [7: 0] dev_vga_legacy_wdata;
    logic dev_vga_legacy_write;
    logic [31: 0] dev_vga_lfb_base;
    logic dev_vga_ready;
    logic [31: 0] dev_vga_rom_base;
    logic dev_vga_rom_enable;
    logic dev_vga_valid;
    logic [31: 0] dev_vga_wdata;
    logic dev_vga_write;
    logic dev_wr_com2_n;
    logic dev_wr_com3_n;
    logic dev_wr_com4_n;
    logic dev_wr_com_n;
    logic dev_wr_dma_n;
    logic dev_wr_ide_n;
    logic dev_wr_lpt2_n;
    logic dev_wr_lpt_n;
    logic dev_wr_pci_n;
    logic dev_wr_pic_m_n;
    logic dev_wr_pic_s_n;
    logic dev_wr_pit_n;
    logic dev_wr_ps2_n;
    logic dev_wr_rtc_n;
    logic dev_wr_sysport_n;

    bus_controller #(
        .P_ENABLE_PCI_VGA (P_ENABLE_PCI_VGA)
    ) u_bus_controller (
        .i_bus_address              (i_bus_address),
        .i_bus_data_write           (i_bus_data_write),
        .o_bus_data_read            (o_bus_data_read),
        .i_bus_valid                (i_bus_valid),
        .i_bus_write_enable         (i_bus_write_enable),
        .i_bus_io_access            (i_bus_io_access),
        .i_bus_be_n                 (i_bus_be_n),
        .o_bus_ready                (o_bus_ready),
        .o_bus_busy                 (o_bus_busy),
        .i_bios_rdata               (i_bios_rdata),
        .i_bios_ready               (i_bios_ready),
        .o_bios_addr                (o_bios_addr),
        .o_bios_req                 (o_bios_req),
        .o_bios_we                  (o_bios_we),
        .o_bios_wstrb               (o_bios_wstrb),
        .o_bios_wdata               (o_bios_wdata),
        .i_ext_bios_rdata           (i_ext_bios_rdata),
        .i_ext_bios_ready           (i_ext_bios_ready),
        .o_ext_bios_addr            (o_ext_bios_addr),
        .o_ext_bios_req             (o_ext_bios_req),
        .o_ext_bios_rom             (o_ext_bios_rom),
        .o_ext_bios_we              (o_ext_bios_we),
        .o_ext_bios_wstrb           (o_ext_bios_wstrb),
        .o_ext_bios_wdata           (o_ext_bios_wdata),
        .i_sdram_rdata              (i_sdram_rdata),
        .i_sdram_ready              (i_sdram_ready),
        .i_sdram_busy               (i_sdram_busy),
        .o_sdram_en                 (o_sdram_en),
        .o_sdram_we                 (o_sdram_we),
        .o_sdram_addr_off           (o_sdram_addr_off),
        .o_sdram_wdata              (o_sdram_wdata),
        .o_sdram_be_n               (o_sdram_be_n),
        .o_vga_mem_en_w             (o_vga_mem_en_w),
        .o_vga_mem_en_r             (o_vga_mem_en_r),
        .o_vga_mem_addr             (o_vga_mem_addr),
        .o_vga_mem_data_w           (o_vga_mem_data_w),
        .i_vga_mem_data_r           (i_vga_mem_data_r),
        .o_vga_io_en_w              (o_vga_io_en_w),
        .o_vga_io_en_r              (o_vga_io_en_r),
        .o_vga_io_addr              (o_vga_io_addr),
        .o_vga_io_data_w            (o_vga_io_data_w),
        .i_vga_io_data_r            (i_vga_io_data_r),
        .o_pic_intr                 (o_pic_intr),
        .i_pic_inta                 (i_pic_inta),
        .i_nmi_ext                  (i_nmi_ext),
        .o_nmi                      (o_nmi),
        .o_pic_inta_vector          (o_pic_inta_vector),
        .o_dev_chip_io_addr         (dev_chip_io_addr),
        .o_dev_chip_io_vld          (dev_chip_io_vld),
        .o_dev_chip_io_we           (dev_chip_io_we),
        .o_dev_cs_com2_n            (dev_cs_com2_n),
        .o_dev_cs_com3_n            (dev_cs_com3_n),
        .o_dev_cs_com4_n            (dev_cs_com4_n),
        .o_dev_cs_com_n             (dev_cs_com_n),
        .o_dev_cs_dma_n             (dev_cs_dma_n),
        .o_dev_cs_ide_n             (dev_cs_ide_n),
        .o_dev_cs_lpt2_n            (dev_cs_lpt2_n),
        .o_dev_cs_lpt_n             (dev_cs_lpt_n),
        .o_dev_cs_pci_n             (dev_cs_pci_n),
        .o_dev_cs_pic_m_n           (dev_cs_pic_m_n),
        .o_dev_cs_pic_s_n           (dev_cs_pic_s_n),
        .o_dev_cs_pit_n             (dev_cs_pit_n),
        .o_dev_cs_ps2_n             (dev_cs_ps2_n),
        .o_dev_cs_rtc_n             (dev_cs_rtc_n),
        .o_dev_cs_sysport_n         (dev_cs_sysport_n),
        .i_dev_dma_master_addr      (dev_dma_master_addr),
        .o_dev_dma_master_rdata     (dev_dma_master_rdata),
        .o_dev_dma_master_ready     (dev_dma_master_ready),
        .i_dev_dma_master_valid     (dev_dma_master_valid),
        .i_dev_dma_master_wdata     (dev_dma_master_wdata),
        .i_dev_dma_master_we        (dev_dma_master_we),
        .i_dev_ide_irq              (dev_ide_irq),
        .i_dev_inta_vector_m        (dev_inta_vector_m),
        .i_dev_inta_vector_s        (dev_inta_vector_s),
        .i_dev_intr_m               (dev_intr_m),
        .i_dev_intr_s               (dev_intr_s),
        .o_dev_ir_m                 (dev_ir_m),
        .o_dev_is_vga_io_access     (dev_is_vga_io_access),
        .o_dev_mux_be_act           (dev_mux_be_act),
        .o_dev_mux_valid            (dev_mux_valid),
        .o_dev_mux_wdata            (dev_mux_wdata),
        .o_dev_mux_we               (dev_mux_we),
        .i_dev_pci_vga_active       (o_pci_vga_active),
        .i_dev_pci_cfg_addr         (dev_pci_cfg_addr),
        .i_dev_pci_cfg_be           (dev_pci_cfg_be),
        .o_dev_pci_cfg_rdata        (dev_pci_cfg_rdata),
        .i_dev_pci_cfg_valid        (dev_pci_cfg_valid),
        .i_dev_pci_cfg_wdata        (dev_pci_cfg_wdata),
        .i_dev_pci_cfg_write        (dev_pci_cfg_write),
        .i_dev_pci_dma_addr         (dev_pci_dma_addr),
        .i_dev_pci_dma_be           (dev_pci_dma_be),
        .o_dev_pci_dma_error        (dev_pci_dma_error),
        .o_dev_pci_dma_ready        (dev_pci_dma_ready),
        .i_dev_pci_dma_valid        (dev_pci_dma_valid),
        .i_dev_pci_dma_wdata        (dev_pci_dma_wdata),
        .i_dev_pci_dma_write        (dev_pci_dma_write),
        .o_dev_pci_elcr             (dev_pci_elcr),
        .o_dev_pci_ide_addr         (dev_pci_ide_addr),
        .i_dev_pci_ide_bars         (dev_pci_ide_bars),
        .o_dev_pci_ide_bm_be        (dev_pci_ide_bm_be),
        .o_dev_pci_ide_bm_hit       (dev_pci_ide_bm_hit),
        .i_dev_pci_ide_bm_rdata     (dev_pci_ide_bm_rdata),
        .o_dev_pci_ide_bm_select    (dev_pci_ide_bm_select),
        .o_dev_pci_ide_bm_wdata     (dev_pci_ide_bm_wdata),
        .i_dev_pci_ide_busy         (dev_pci_ide_busy),
        .i_dev_pci_ide_command      (dev_pci_ide_command),
        .o_dev_pci_ide_native_irq   (dev_pci_ide_native_irq),
        .i_dev_pci_ide_raw_cfg      (dev_pci_ide_raw_cfg),
        .o_dev_pci_ide_select       (dev_pci_ide_select),
        .o_dev_pic_cascade_selected (dev_pic_cascade_selected),
        .o_dev_pic_slave_ir_merged  (dev_pic_slave_ir_merged),
        .i_dev_pit_out0             (dev_pit_out0),
        .i_dev_ps2_aux_irq          (dev_ps2_aux_irq),
        .i_dev_ps2_kbd_irq          (dev_ps2_kbd_irq),
        .i_dev_r_com                (dev_r_com),
        .i_dev_r_com2               (dev_r_com2),
        .i_dev_r_com3               (dev_r_com3),
        .i_dev_r_com4               (dev_r_com4),
        .i_dev_r_dma                (dev_r_dma),
        .i_dev_r_ide                (dev_r_ide),
        .i_dev_r_lpt                (dev_r_lpt),
        .i_dev_r_lpt2               (dev_r_lpt2),
        .i_dev_r_pci                (dev_r_pci),
        .i_dev_r_pic_m              (dev_r_pic_m),
        .i_dev_r_pic_s              (dev_r_pic_s),
        .i_dev_r_pit                (dev_r_pit),
        .i_dev_r_ps2                (dev_r_ps2),
        .i_dev_r_rtc                (dev_r_rtc),
        .i_dev_r_sysport            (dev_r_sysport),
        .o_dev_rd_com2_n            (dev_rd_com2_n),
        .o_dev_rd_com3_n            (dev_rd_com3_n),
        .o_dev_rd_com4_n            (dev_rd_com4_n),
        .o_dev_rd_com_n             (dev_rd_com_n),
        .o_dev_rd_dma_n             (dev_rd_dma_n),
        .o_dev_rd_ide_n             (dev_rd_ide_n),
        .o_dev_rd_lpt2_n            (dev_rd_lpt2_n),
        .o_dev_rd_lpt_n             (dev_rd_lpt_n),
        .o_dev_rd_pci_n             (dev_rd_pci_n),
        .o_dev_rd_pic_m_n           (dev_rd_pic_m_n),
        .o_dev_rd_pic_s_n           (dev_rd_pic_s_n),
        .o_dev_rd_pit_n             (dev_rd_pit_n),
        .o_dev_rd_ps2_n             (dev_rd_ps2_n),
        .o_dev_rd_rtc_n             (dev_rd_rtc_n),
        .o_dev_rd_sysport_n         (dev_rd_sysport_n),
        .i_dev_rtc_irq              (dev_rtc_irq),
        .i_dev_rtc_nmi_mask         (dev_rtc_nmi_mask),
        .i_dev_sysport_a20_en       (dev_sysport_a20_en),
        .i_dev_vga_addr             (dev_vga_addr),
        .i_dev_vga_bank             (dev_vga_bank),
        .i_dev_vga_be               (dev_vga_be),
        .i_dev_vga_cfg_rdata        (dev_vga_cfg_rdata),
        .o_dev_vga_cfg_select       (dev_vga_cfg_select),
        .i_dev_vga_command          (dev_vga_command),
        .i_dev_vga_io_rdata         (dev_vga_io_rdata),
        .i_dev_vga_io_ready         (dev_vga_io_ready),
        .i_dev_vga_legacy_addr      (dev_vga_legacy_addr),
        .i_dev_vga_legacy_wdata     (dev_vga_legacy_wdata),
        .i_dev_vga_legacy_write     (dev_vga_legacy_write),
        .i_dev_vga_lfb_base         (dev_vga_lfb_base),
        .o_dev_vga_ready            (dev_vga_ready),
        .i_dev_vga_rom_base         (dev_vga_rom_base),
        .i_dev_vga_rom_enable       (dev_vga_rom_enable),
        .i_dev_vga_valid            (dev_vga_valid),
        .i_dev_vga_wdata            (dev_vga_wdata),
        .i_dev_vga_write            (dev_vga_write),
        .o_dev_wr_com2_n            (dev_wr_com2_n),
        .o_dev_wr_com3_n            (dev_wr_com3_n),
        .o_dev_wr_com4_n            (dev_wr_com4_n),
        .o_dev_wr_com_n             (dev_wr_com_n),
        .o_dev_wr_dma_n             (dev_wr_dma_n),
        .o_dev_wr_ide_n             (dev_wr_ide_n),
        .o_dev_wr_lpt2_n            (dev_wr_lpt2_n),
        .o_dev_wr_lpt_n             (dev_wr_lpt_n),
        .o_dev_wr_pci_n             (dev_wr_pci_n),
        .o_dev_wr_pic_m_n           (dev_wr_pic_m_n),
        .o_dev_wr_pic_s_n           (dev_wr_pic_s_n),
        .o_dev_wr_pit_n             (dev_wr_pit_n),
        .o_dev_wr_ps2_n             (dev_wr_ps2_n),
        .o_dev_wr_rtc_n             (dev_wr_rtc_n),
        .o_dev_wr_sysport_n         (dev_wr_sysport_n),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    // Bus devices
    chip_8237_dma u_chip_dma (
        .i_cs_n         (dev_cs_dma_n),
        .i_rd_n         (dev_rd_dma_n),
        .i_wr_n         (dev_wr_dma_n),
        .i_addr         (dev_chip_io_addr),
        .i_d            (dev_mux_wdata[7:0]),
        .o_d            (dev_r_dma),
        .i_drq          (1'b0),
        .o_dack         (),
        .o_tc           (),
        .i_device_data  (8'h00),
        .o_device_data  (),
        .o_master_valid (dev_dma_master_valid),
        .i_master_ready (dev_dma_master_ready),
        .o_master_we    (dev_dma_master_we),
        .o_master_addr  (dev_dma_master_addr),
        .o_master_wdata (dev_dma_master_wdata),
        .i_master_rdata (dev_dma_master_rdata),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    chip_8259_pic u_chip_pic_m (
        .i_cs_n        (dev_cs_pic_m_n),
        .i_rd_n        (dev_rd_pic_m_n),
        .i_wr_n        (dev_wr_pic_m_n),
        .i_a0          (dev_chip_io_addr[0]),
        .i_d           (i_bus_data_write[ 7: 0]),
        .o_d           (dev_r_pic_m),
        .i_ir          (dev_ir_m),
        .i_elcr        (dev_pci_elcr[7: 0]),
        .o_intr        (dev_intr_m),
        .i_inta        (i_pic_inta),
        .o_inta_vector (dev_inta_vector_m),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    chip_8259_pic u_chip_pic_s (
        .i_cs_n        (dev_cs_pic_s_n),
        .i_rd_n        (dev_rd_pic_s_n),
        .i_wr_n        (dev_wr_pic_s_n),
        .i_a0          (dev_chip_io_addr[0]),
        .i_d           (i_bus_data_write[ 7: 0]),
        .o_d           (dev_r_pic_s),
        .i_ir          (dev_pic_slave_ir_merged),
        .i_elcr        (dev_pci_elcr[15: 8]),
        .o_intr        (dev_intr_s),
        .i_inta        (i_pic_inta && dev_pic_cascade_selected),
        .o_inta_vector (dev_inta_vector_s),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    chip_8254_pit #(
        .P_TICK_DIV (P_PIT_TICK_DIV)
    ) u_chip_pit (
        .i_cs_n (dev_cs_pit_n),
        .i_rd_n (dev_rd_pit_n),
        .i_wr_n (dev_wr_pit_n),
        .i_a    (dev_chip_io_addr[ 1: 0]),
        .i_d    (i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_pit),
        .o_out0 (dev_pit_out0),
        .o_out2 (dev_pit_out2),
        .clk    (clk),
        .rst_n  (rst_n)
    );

    chip_i8042_ps2 #(
        .P_USE_REAL_PS2 (P_USE_PS2_PHY),
        .P_CLK_HZ       (P_PS2_CLK_HZ)
    ) u_chip_ps2 (
        .i_cs_n                               (dev_cs_ps2_n),
        .i_rd_n                               (dev_rd_ps2_n),
        .i_wr_n                               (dev_wr_ps2_n),
        .i_a0                                 (dev_chip_io_addr[2]),
        .i_d                                  (i_bus_data_write[ 7: 0]),
        .o_d                                  (dev_r_ps2),
        .i_kbd_push                           (1'b0),
        .i_kbd_data                           (8'h0),
        .i_aux_push                           (1'b0),
        .i_aux_data                           (8'h0),
        .o_kbd_irq                            (dev_ps2_kbd_irq),
        .o_aux_irq                            (dev_ps2_aux_irq),
        .o_chip_i8042_ps2_phy_ps2_kbd_clk_out (o_soc_chipset_phy_ps2_kbd_clk_out),
        .o_chip_i8042_ps2_phy_ps2_kbd_clk_oe  (o_soc_chipset_phy_ps2_kbd_clk_oe),
        .i_chip_i8042_ps2_phy_ps2_kbd_clk_in  (i_soc_chipset_phy_ps2_kbd_clk_in),
        .o_chip_i8042_ps2_phy_ps2_kbd_dat_out (o_soc_chipset_phy_ps2_kbd_dat_out),
        .o_chip_i8042_ps2_phy_ps2_kbd_dat_oe  (o_soc_chipset_phy_ps2_kbd_dat_oe),
        .i_chip_i8042_ps2_phy_ps2_kbd_dat_in  (i_soc_chipset_phy_ps2_kbd_dat_in),
        .o_chip_i8042_ps2_phy_ps2_aux_clk_out (o_soc_chipset_phy_ps2_aux_clk_out),
        .o_chip_i8042_ps2_phy_ps2_aux_clk_oe  (o_soc_chipset_phy_ps2_aux_clk_oe),
        .i_chip_i8042_ps2_phy_ps2_aux_clk_in  (i_soc_chipset_phy_ps2_aux_clk_in),
        .o_chip_i8042_ps2_phy_ps2_aux_dat_out (o_soc_chipset_phy_ps2_aux_dat_out),
        .o_chip_i8042_ps2_phy_ps2_aux_dat_oe  (o_soc_chipset_phy_ps2_aux_dat_oe),
        .i_chip_i8042_ps2_phy_ps2_aux_dat_in  (i_soc_chipset_phy_ps2_aux_dat_in),
        .clk                                  (clk),
        .rst_n                                (rst_n)
    );

    chip_pc_sysport u_chip_sysport (
        .i_cs_n       (dev_cs_sysport_n),
        .i_rd_n       (dev_rd_sysport_n),
        .i_wr_n       (dev_wr_sysport_n),
        .i_addr       (dev_chip_io_addr),
        .i_d          (i_bus_data_write[ 7: 0]),
        .o_d          (dev_r_sysport),
        .i_pit_out2   (dev_pit_out2),
        .o_a20_en     (dev_sysport_a20_en),
        .o_fast_reset (o_fast_reset),
        .o_speaker    (o_speaker),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    chip_mc146818_rtc #(
        .P_EXT_MEMORY_KB (P_ENABLE_PCI_VGA ? 16'd11264 : 16'd0),
        .P_CLK_HZ        (P_RTC_CLK_HZ)
    ) u_chip_rtc (
        .i_cs_n     (dev_cs_rtc_n),
        .i_rd_n     (dev_rd_rtc_n),
        .i_wr_n     (dev_wr_rtc_n),
        .i_a0       (dev_chip_io_addr[0]),
        .i_d        (i_bus_data_write[ 7: 0]),
        .o_d        (dev_r_rtc),
        .o_rtc_irq  (dev_rtc_irq),
        .o_nmi_mask (dev_rtc_nmi_mask),
        .clk        (clk),
        .rst_n      (rst_n)
    );

    chip_ns16550_com u_chip_com1 (
        .i_cs_n    (dev_cs_com_n),
        .i_rd_n    (dev_rd_com_n),
        .i_wr_n    (dev_wr_com_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    chip_ns16550_com u_chip_com2 (
        .i_cs_n    (dev_cs_com2_n),
        .i_rd_n    (dev_rd_com2_n),
        .i_wr_n    (dev_wr_com2_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com2),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    chip_ns16550_com u_chip_com3 (
        .i_cs_n    (dev_cs_com3_n),
        .i_rd_n    (dev_rd_com3_n),
        .i_wr_n    (dev_wr_com3_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com3),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    chip_ns16550_com u_chip_com4 (
        .i_cs_n    (dev_cs_com4_n),
        .i_rd_n    (dev_rd_com4_n),
        .i_wr_n    (dev_wr_com4_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com4),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    chip_centronics_lpt u_chip_lpt1 (
        .i_cs_n (dev_cs_lpt_n),
        .i_rd_n (dev_rd_lpt_n),
        .i_wr_n (dev_wr_lpt_n),
        .i_a    (dev_chip_io_addr[ 2: 0]),
        .i_d    (i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_lpt),
        .clk    (clk),
        .rst_n  (rst_n)
    );

    chip_centronics_lpt u_chip_lpt2 (
        .i_cs_n (dev_cs_lpt2_n),
        .i_rd_n (dev_rd_lpt2_n),
        .i_wr_n (dev_wr_lpt2_n),
        .i_a    (dev_chip_io_addr[ 2: 0]),
        .i_d    (i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_lpt2),
        .clk    (clk),
        .rst_n  (rst_n)
    );

    ide_controller #(
        .P_SECTOR_BYTES  (512),
        .P_SECTOR_COUNT  (P_DISK_SECTOR_COUNT),
        .P_USE_SDIO_DISK (P_USE_SDIO_DISK),
        .P_CLK_HZ        (P_CLK_HZ),
        .P_ENABLE_DMA    (1'b1)
    ) u_ide (
        .i_cs_n                            (dev_cs_ide_n),
        .i_rd_n                            (dev_rd_ide_n),
        .i_wr_n                            (dev_wr_ide_n),
        .i_addr                            (dev_pci_ide_addr),
        .i_wdata                           (i_bus_data_write[15: 0]),
        .o_rdata                           (dev_r_ide),
        .o_irq                             (dev_ide_irq),
        .o_command_busy                    (dev_pci_ide_busy),
        .o_dma_request                     (dev_ata_dma_request),
        .o_dma_error                       (dev_ata_dma_error),
        .o_dma_to_memory                   (dev_ata_dma_to_memory),
        .o_dma_bytes                       (dev_ata_dma_bytes),
        .o_dma_disk_valid                  (dev_ata_dma_disk_valid),
        .o_dma_disk_word                   (dev_ata_dma_disk_word),
        .i_dma_disk_ready                  (dev_ata_dma_disk_ready),
        .i_dma_memory_valid                (dev_ata_dma_memory_valid),
        .i_dma_memory_word                 (dev_ata_dma_memory_word),
        .o_dma_memory_ready                (dev_ata_dma_memory_ready),
        .i_dma_fault                       (dev_ata_dma_fault),
        .o_ide_controller_phy_sdio_clk     (o_soc_chipset_phy_clk),
        .o_ide_controller_phy_sdio_cmd_out (o_soc_chipset_phy_cmd_o),
        .o_ide_controller_phy_sdio_cmd_oe  (o_soc_chipset_phy_cmd_oe),
        .i_ide_controller_phy_sdio_cmd_in  (i_soc_chipset_phy_cmd_i),
        .o_ide_controller_phy_sdio_dat_out (o_soc_chipset_phy_dat_o),
        .o_ide_controller_phy_sdio_dat_oe  (o_soc_chipset_phy_dat_oe),
        .i_ide_controller_phy_sdio_dat_in  (i_soc_chipset_phy_dat_i),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

    pci_host_bridge u_pci_host_bridge (
        .i_cs_n      (dev_cs_pci_n),
        .i_rd_n      (dev_rd_pci_n),
        .i_wr_n      (dev_wr_pci_n),
        .i_port      (dev_chip_io_addr[2: 0]),
        .i_be_n      (i_bus_be_n),
        .i_wdata     (dev_mux_wdata),
        .o_rdata     (dev_r_pci),
        .o_cfg_valid (dev_pci_cfg_valid),
        .o_cfg_write (dev_pci_cfg_write),
        .o_cfg_addr  (dev_pci_cfg_addr),
        .o_cfg_be    (dev_pci_cfg_be),
        .o_cfg_wdata (dev_pci_cfg_wdata),
        .i_cfg_rdata (dev_pci_cfg_rdata),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    pci_config_function #(
        .P_COMMAND_RESET        (3'b001),
        .P_VENDOR_ID            (16'h1234),
        .P_DEVICE_ID            (16'h86D1),
        .P_CLASS_CODE           (24'h010182),
        .P_INTERRUPT_PIN        (8'd1),
        .P_INTERRUPT_LINE_RESET (8'd11),
        .P_BAR_MASKS            ({32'h0, 32'hFFFF_FFF0, 32'h0, 32'h0, 32'hFFFF_FFFC, 32'hFFFF_FFF8}),
        .P_BAR_IO               (6'b010011)
    ) u_pci_ide_config (
        .i_select         (dev_pci_ide_select),
        .i_write          (dev_pci_cfg_write),
        .i_reg            (dev_pci_cfg_addr[7: 2]),
        .i_be             (dev_pci_cfg_be),
        .i_wdata          (dev_pci_cfg_wdata),
        .i_status_set     (16'h0000),
        .i_interrupt      (dev_pci_ide_native_irq),
        .o_rdata          (dev_pci_ide_raw_cfg),
        .o_command        (dev_pci_ide_command),
        .o_bar_base       (dev_pci_ide_bars),
        .o_rom_base       (),
        .o_rom_enable     (),
        .o_interrupt_line (),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    ide_bus_master_dma u_pci_ide_dma (
        .i_reg_valid         (dev_chip_io_vld && dev_pci_ide_bm_hit && !dev_chip_io_addr[3]),
        .i_reg_write         (dev_chip_io_we),
        .i_reg_select        (dev_pci_ide_bm_select),
        .i_reg_be            (dev_pci_ide_bm_be),
        .i_reg_wdata         (dev_pci_ide_bm_wdata),
        .o_reg_rdata         (dev_pci_ide_bm_rdata),
        .i_bus_master_enable (dev_pci_ide_command[2]),
        .i_ata_request       (dev_ata_dma_request),
        .i_ata_to_memory     (dev_ata_dma_to_memory),
        .i_ata_bytes         (dev_ata_dma_bytes),
        .i_ata_irq           (dev_ide_irq),
        .i_ata_error         (dev_ata_dma_error),
        .i_disk_word_valid   (dev_ata_dma_disk_valid),
        .i_disk_word         (dev_ata_dma_disk_word),
        .o_disk_word_ready   (dev_ata_dma_disk_ready),
        .o_memory_word_valid (dev_ata_dma_memory_valid),
        .o_memory_word       (dev_ata_dma_memory_word),
        .i_memory_word_ready (dev_ata_dma_memory_ready),
        .o_disk_to_memory    (),
        .o_done              (),
        .o_fault             (dev_ata_dma_fault),
        .o_mem_valid         (dev_pci_dma_valid),
        .o_mem_write         (dev_pci_dma_write),
        .o_mem_addr          (dev_pci_dma_addr),
        .o_mem_wdata         (dev_pci_dma_wdata),
        .o_mem_be            (dev_pci_dma_be),
        .i_mem_ready         (dev_pci_dma_ready),
        .i_mem_error         (dev_pci_dma_error),
        .i_mem_rdata         (i_sdram_rdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    generate
        if (P_ENABLE_PCI_VGA) begin : g_pci_vga
            pci_vga_display #(.P_DIVIDE_640_PIXEL (1'b1)) u_display (
                .i_cfg_select   (dev_vga_cfg_select),
                .i_cfg_write    (dev_pci_cfg_write),
                .i_cfg_reg      (dev_pci_cfg_addr[7:2]),
                .i_cfg_be       (dev_pci_cfg_be),
                .i_cfg_wdata    (dev_pci_cfg_wdata),
                .o_cfg_rdata    (dev_vga_cfg_rdata),
                .i_io_valid     (dev_is_vga_io_access && dev_mux_valid),
                .i_io_write     (dev_mux_we),
                .i_io_addr      (dev_chip_io_addr),
                .i_io_be        (dev_mux_be_act[1:0]),
                .i_io_wdata     (dev_mux_wdata[15:0]),
                .o_io_ready     (dev_vga_io_ready),
                .o_io_rdata     (dev_vga_io_rdata),
                .o_legacy_write (dev_vga_legacy_write),
                .o_legacy_addr  (dev_vga_legacy_addr),
                .o_legacy_wdata (dev_vga_legacy_wdata),
                .i_mem_valid    (1'b0),
                .i_mem_write    (1'b0),
                .i_mem_addr     (32'h0),
                .i_mem_wdata    (8'h0),
                .o_mem_ready    (),
                .o_mem_rdata    (),
                .o_vram_valid   (dev_vga_valid),
                .o_vram_write   (dev_vga_write),
                .o_vram_addr    (dev_vga_addr),
                .o_vram_wdata   (dev_vga_wdata),
                .o_vram_be      (dev_vga_be),
                .i_vram_ready   (dev_vga_ready),
                .i_vram_rdata   (i_sdram_rdata),
                .o_rgb          (o_soc_chipset_phy_pci_vga_rgb),
                .o_hsync        (o_soc_chipset_phy_pci_vga_hsync),
                .o_vsync        (o_soc_chipset_phy_pci_vga_vsync),
                .o_underflow    (),
                .o_vbe_enabled  (o_pci_vga_active),
                .o_lfb_base     (dev_vga_lfb_base),
                .o_rom_base     (dev_vga_rom_base),
                .o_rom_enable   (dev_vga_rom_enable),
                .o_bank         (dev_vga_bank),
                .o_command      (dev_vga_command),
                .i_mem_clk      (clk),
                .i_mem_rst_n    (rst_n),
                .i_pixel_clk    (clk),
                .i_pixel_rst_n  (rst_n)
            );
        end else begin : g_no_pci_vga
            assign dev_vga_cfg_rdata = 32'hFFFF_FFFF;
            assign dev_vga_io_ready = 1'b0;
            assign dev_vga_io_rdata = 16'hFFFF;
            assign dev_vga_legacy_write = 1'b0;
            assign dev_vga_legacy_addr = 16'h0;
            assign dev_vga_legacy_wdata = 8'h0;
            assign dev_vga_valid = 1'b0;
            assign dev_vga_write = 1'b0;
            assign dev_vga_addr = 32'h0;
            assign dev_vga_wdata = 32'h0;
            assign dev_vga_be = 4'h0;
            assign dev_vga_lfb_base = 32'h0;
            assign dev_vga_rom_base = 32'h0;
            assign dev_vga_rom_enable = 1'b0;
            assign dev_vga_bank = 16'h0;
            assign dev_vga_command = 3'h0;
            assign o_pci_vga_active = 1'b0;
            assign o_soc_chipset_phy_pci_vga_rgb = 24'h0;
            assign o_soc_chipset_phy_pci_vga_hsync = 1'b1;
            assign o_soc_chipset_phy_pci_vga_vsync = 1'b1;
        end
    endgenerate
endmodule
