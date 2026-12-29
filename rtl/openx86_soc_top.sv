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
//  File       : openx86_soc_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  OpenX86 SoC integration and bus device instantiation.
// ----------------------------------------------------------------------------
//  Description:
//  Connects the CPU bridge and bus controller to the chipset, IDE, VGA,
//  SDRAM and board interfaces. The controller supplies device select and
//  access signals and receives responses, interrupts and DMA requests.
//  Device clocks and resets use the SoC clock and reset. Physical SDRAM
//  and SDIO signals are connected to the board ports here.
// ============================================================================

module openx86_soc_top #(
    parameter bit P_USE_SDIO_DISK     = 1'b0,
    parameter bit P_USE_PS2_PHY       = 1'b1,
    parameter bit P_BEHAVIORAL_MEM    = 1'b1,
    parameter int P_DISK_SECTOR_COUNT = 2880,
    parameter int P_PIT_TICK_DIV      = 1
) (
    // =========================
    // VGA: RGB444 + sync
    // =========================
    output logic         o_vga_hsync,
    output logic         o_vga_vsync,
    output logic [3: 0]  o_vga_r,
    output logic [3: 0]  o_vga_g,
    output logic [3: 0]  o_vga_b,
    output logic [23: 0] o_vga_rgb,

    // =========================
    // PS/2: open-drain; each line has (output data, output enable, bus readback)
    // =========================
    output logic         o_ps2_kbd_clk_out,
    output logic         o_ps2_kbd_clk_oe,
    input  logic         i_ps2_kbd_clk_in,
    output logic         o_ps2_kbd_dat_out,
    output logic         o_ps2_kbd_dat_oe,
    input  logic         i_ps2_kbd_dat_in,
    output logic         o_ps2_aux_clk_out,
    output logic         o_ps2_aux_clk_oe,
    input  logic         i_ps2_aux_clk_in,
    output logic         o_ps2_aux_dat_out,
    output logic         o_ps2_aux_dat_oe,
    input  logic         i_ps2_aux_dat_in,

    // =========================
    // SDIO / SD 4-bit (IDE channel; PHY on-chip)
    // =========================
    output logic         o_sdio_clk,
    inout  logic         io_sdio_cmd,
    inout  logic [3: 0]  io_sdio_dat,

    // =========================
    // SDRAM physical interface (x16 device)
    // =========================
    output logic         o_sdram_clk,
    output logic         o_sdram_cke,
    output logic         o_sdram_cs_n,
    output logic         o_sdram_ras_n,
    output logic         o_sdram_cas_n,
    output logic         o_sdram_we_n,
    output logic [1: 0]  o_sdram_ba,
    output logic [12: 0] o_sdram_a,
    output logic [1: 0]  o_sdram_dqm,
    inout  logic [15: 0] io_sdram_dq,

    // =========================
    // external system BIOS and VGA option ROM shadow interfaces
    // =========================
    output logic [16: 0] o_openx86_soc_top_bios_addr,
    output logic         o_openx86_soc_top_bios_req,
    output logic         o_openx86_soc_top_bios_we,
    output logic [3: 0]  o_openx86_soc_top_bios_wstrb,
    output logic [31: 0] o_openx86_soc_top_bios_wdata,
    input  logic [31: 0] i_openx86_soc_top_bios_rdata,
    input  logic         i_openx86_soc_top_bios_ready,
    output logic [16: 0] o_openx86_soc_top_ext_bios_addr,
    output logic         o_openx86_soc_top_ext_bios_req,
    output logic         o_openx86_soc_top_ext_bios_we,
    output logic         o_openx86_soc_top_ext_bios_rom,
    output logic [3: 0]  o_openx86_soc_top_ext_bios_wstrb,
    output logic [31: 0] o_openx86_soc_top_ext_bios_wdata,
    input  logic [31: 0] i_openx86_soc_top_ext_bios_rdata,
    input  logic         i_openx86_soc_top_ext_bios_ready,

    // =========================
    // board-level clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    // ============================================================
    // CPU bus signals
    // ============================================================
    logic        bus_valid;
    logic        bus_ready;
    logic        bus_busy;
    logic        bus_we;
    logic        bus_io;
    logic [31: 0] bus_addr;
    logic [31: 0] bus_rdata;
    logic [31: 0] bus_wdata;
    logic [ 3: 0] bus_be_n;

    // ============================================================
    // VGA memory interface
    // ============================================================
    logic pci_vga_active, pci_vga_hsync, pci_vga_vsync;
    logic [23: 0] pci_vga_rgb;
    logic legacy_hsync, legacy_vsync;
    logic [3: 0] legacy_r, legacy_g, legacy_b;
    assign o_vga_hsync = pci_vga_active ? pci_vga_hsync : legacy_hsync;
    assign o_vga_vsync = pci_vga_active ? pci_vga_vsync : legacy_vsync;
    assign o_vga_rgb = pci_vga_active ? pci_vga_rgb : {legacy_r, legacy_r, legacy_g, legacy_g, legacy_b, legacy_b};
    assign o_vga_r = o_vga_rgb[23:20];
    assign o_vga_g = o_vga_rgb[15:12];
    assign o_vga_b = o_vga_rgb[7:4];
    logic        vga_mem_en_w;
    logic        vga_mem_en_r;
    logic [19: 0] vga_mem_addr;
    logic [ 7: 0]  vga_mem_data_w;
    logic [ 7: 0]  vga_mem_data_r;

    // ============================================================
    // VGA I/O interface
    // ============================================================
    logic        vga_io_en_w;
    logic        vga_io_en_r;
    logic [15: 0] vga_io_addr;
    logic [ 7: 0]  vga_io_data_w;
    logic [ 7: 0]  vga_io_data_r;

    logic        o_sdram_en;     // SDRAM controller access request
    logic        o_sdram_we;
    logic [23: 0] o_sdram_addr_off;
    logic [31: 0] o_sdram_wdata;
    logic [ 3: 0] o_sdram_be_n;
    logic [31: 0] i_sdram_rdata;
    logic        i_sdram_ready;
    logic        i_sdram_busy;

    logic        sdram_phy_cs_n, sdram_phy_ras_n, sdram_phy_cas_n, sdram_phy_we_n;
    logic [ 1: 0]  sdram_phy_ba;
    logic [12: 0] sdram_phy_a;
    logic [ 1: 0]  sdram_phy_dqm;
    logic [15: 0] sdram_phy_dq_out;  // DQ output data
    logic        sdram_phy_dq_oe;    // DQ output enable
    logic        sdram_phy_clk, sdram_phy_cke;

    logic        pic_intr;       // master PIC INTR to CPU
    logic        nmi_cpu;        // NMI to CPU (masked by 0x70 bit 7; no external source currently connected)
    logic        pc_speaker;     // speaker output (PIT T2 OUT & 0x61 bit 1)
    logic        fast_reset;     // 0x92 bit 0 fast reset (latched level, not currently wired to CPU reset)

    logic        cpu_ads_n;
    logic [31: 0] cpu_address;
    logic [31: 0] cpu_data_out;
    logic        cpu_data_oe;
    logic [31: 0] cpu_data_in;
    logic [ 3: 0] cpu_be_n;
    logic        cpu_wr_n;
    logic        cpu_dc_n;
    logic        cpu_mio_n;
    logic        cpu_blast_n;
    logic        cpu_bready_n;
    logic        cpu_hold;
    logic        cpu_hlda;
    logic        cpu_ferr_n;

    logic [ 7: 0] pic_inta_vector;
    logic         pic_inta;
    cpu_top u_cpu (
        .o_ads_n       (cpu_ads_n),
        .o_address     (cpu_address),
        .o_data_out    (cpu_data_out),
        .o_data_oe     (cpu_data_oe),
        .i_data_in     (cpu_data_in),
        .o_be_n        (cpu_be_n),
        .o_wr_n        (cpu_wr_n),
        .o_dc_n        (cpu_dc_n),
        .o_mio_n       (cpu_mio_n),
        .o_blast_n     (cpu_blast_n),
        .i_bready_n    (cpu_bready_n),
        .i_hold        (cpu_hold),
        .o_hlda        (cpu_hlda),
        .i_intr        (pic_intr),
        .i_inta_vector (pic_inta_vector),
        .o_inta        (pic_inta),
        .i_nmi         (nmi_cpu),
        .o_ferr_n      (cpu_ferr_n),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    assign cpu_hold = 1'b0;

    soc_bus_bridge u_cpu_bridge (
        .i_ads_n            (cpu_ads_n),
        .i_address          (cpu_address),
        .i_data_out         (cpu_data_out),
        .i_data_oe          (cpu_data_oe),
        .o_data_in          (cpu_data_in),
        .i_be_n             (cpu_be_n),
        .i_wr_n             (cpu_wr_n),
        .i_mio_n            (cpu_mio_n),
        .i_blast_n          (cpu_blast_n),
        .o_bready_n         (cpu_bready_n),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_ready),
        .i_bus_busy         (bus_busy),
        .o_bus_write_enable (bus_we),
        .o_bus_io_access    (bus_io),
        .o_bus_address      (bus_addr),
        .i_bus_read_data    (bus_rdata),
        .o_bus_write_data   (bus_wdata),
        .o_bus_be_n         (bus_be_n),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    logic        b_sd_nat_clk;   // IDE to native-host clock
    logic        b_sd_cmd_o;
    logic        b_sd_cmd_oe;
    logic        b_nat_cmd_i;
    logic [ 3: 0]  b_sd_dat_o;
    logic        b_sd_dat_oe;
    logic [ 3: 0]  b_nat_dat_i;
    logic        sdio_cmd_out;  // PHY-side CMD drive
    logic        sdio_cmd_oe;
    logic        sdio_cmd_in;
    logic [ 3: 0]  sdio_dat_out;
    logic        sdio_dat_oe;
    logic [ 3: 0]  sdio_dat_in;

    // SDRAM DQ: driven only when the controller asserts OE; otherwise high-impedance.
    assign io_sdram_dq = sdram_phy_dq_oe ? sdram_phy_dq_out : 16'hZZZZ;

    // SDRAM command/address pins connect directly to the board-level package
    assign o_sdram_clk   = sdram_phy_clk;
    assign o_sdram_cke   = sdram_phy_cke;
    assign o_sdram_cs_n  = sdram_phy_cs_n;
    assign o_sdram_ras_n = sdram_phy_ras_n;
    assign o_sdram_cas_n = sdram_phy_cas_n;
    assign o_sdram_we_n  = sdram_phy_we_n;
    assign o_sdram_ba    = sdram_phy_ba;
    assign o_sdram_a     = sdram_phy_a;
    assign o_sdram_dqm   = sdram_phy_dqm;

    // SDIO CMD/DAT: tri-stated at the top level to meet synthesis structural requirements for inout ports
    assign io_sdio_cmd = sdio_cmd_oe ? sdio_cmd_out : 1'bz;
    assign sdio_cmd_in = io_sdio_cmd;
    assign io_sdio_dat = sdio_dat_oe ? sdio_dat_out : 4'bzzzz;
    assign sdio_dat_in = io_sdio_dat;

    localparam int LP_PS2_CLK_HZ = 100_000;
    localparam bit LP_ENABLE_PCI_VGA = 1'b1;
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
    logic [3: 0] dev_i_bus_be_n;
    logic [31: 0] dev_i_bus_data_write;
    logic dev_i_pic_inta;
    logic dev_i_ps2_aux_clk_in;
    logic dev_i_ps2_aux_dat_in;
    logic dev_i_ps2_kbd_clk_in;
    logic dev_i_ps2_kbd_dat_in;
    logic dev_i_sdio_cmd_i;
    logic [3: 0] dev_i_sdio_dat_i;
    logic [31: 0] dev_i_sdram_rdata;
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
    logic dev_o_fast_reset;
    logic dev_o_pci_vga_active;
    logic dev_o_pci_vga_hsync;
    logic [23: 0] dev_o_pci_vga_rgb;
    logic dev_o_pci_vga_vsync;
    logic dev_o_ps2_aux_clk_oe;
    logic dev_o_ps2_aux_clk_out;
    logic dev_o_ps2_aux_dat_oe;
    logic dev_o_ps2_aux_dat_out;
    logic dev_o_ps2_kbd_clk_oe;
    logic dev_o_ps2_kbd_clk_out;
    logic dev_o_ps2_kbd_dat_oe;
    logic dev_o_ps2_kbd_dat_out;
    logic dev_o_sdio_clk;
    logic dev_o_sdio_cmd_o;
    logic dev_o_sdio_cmd_oe;
    logic [3: 0] dev_o_sdio_dat_o;
    logic dev_o_sdio_dat_oe;
    logic dev_o_speaker;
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
    logic dev_pit_out1_unused;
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
        .P_ENABLE_PCI_VGA (1'b1)
    ) u_bus_controller (
        .i_dev_ata_dma_bytes        (dev_ata_dma_bytes),
        .i_dev_ata_dma_disk_ready   (dev_ata_dma_disk_ready),
        .i_dev_ata_dma_disk_valid   (dev_ata_dma_disk_valid),
        .i_dev_ata_dma_disk_word    (dev_ata_dma_disk_word),
        .i_dev_ata_dma_error        (dev_ata_dma_error),
        .i_dev_ata_dma_fault        (dev_ata_dma_fault),
        .i_dev_ata_dma_memory_ready (dev_ata_dma_memory_ready),
        .i_dev_ata_dma_memory_valid (dev_ata_dma_memory_valid),
        .i_dev_ata_dma_memory_word  (dev_ata_dma_memory_word),
        .i_dev_ata_dma_request      (dev_ata_dma_request),
        .i_dev_ata_dma_to_memory    (dev_ata_dma_to_memory),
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
        .o_dev_i_bus_be_n           (dev_i_bus_be_n),
        .o_dev_i_bus_data_write     (dev_i_bus_data_write),
        .o_dev_i_pic_inta           (dev_i_pic_inta),
        .o_dev_i_ps2_aux_clk_in     (dev_i_ps2_aux_clk_in),
        .o_dev_i_ps2_aux_dat_in     (dev_i_ps2_aux_dat_in),
        .o_dev_i_ps2_kbd_clk_in     (dev_i_ps2_kbd_clk_in),
        .o_dev_i_ps2_kbd_dat_in     (dev_i_ps2_kbd_dat_in),
        .o_dev_i_sdio_cmd_i         (dev_i_sdio_cmd_i),
        .o_dev_i_sdio_dat_i         (dev_i_sdio_dat_i),
        .o_dev_i_sdram_rdata        (dev_i_sdram_rdata),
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
        .i_dev_o_fast_reset         (dev_o_fast_reset),
        .i_dev_o_pci_vga_active     (dev_o_pci_vga_active),
        .i_dev_o_pci_vga_hsync      (dev_o_pci_vga_hsync),
        .i_dev_o_pci_vga_rgb        (dev_o_pci_vga_rgb),
        .i_dev_o_pci_vga_vsync      (dev_o_pci_vga_vsync),
        .i_dev_o_ps2_aux_clk_oe     (dev_o_ps2_aux_clk_oe),
        .i_dev_o_ps2_aux_clk_out    (dev_o_ps2_aux_clk_out),
        .i_dev_o_ps2_aux_dat_oe     (dev_o_ps2_aux_dat_oe),
        .i_dev_o_ps2_aux_dat_out    (dev_o_ps2_aux_dat_out),
        .i_dev_o_ps2_kbd_clk_oe     (dev_o_ps2_kbd_clk_oe),
        .i_dev_o_ps2_kbd_clk_out    (dev_o_ps2_kbd_clk_out),
        .i_dev_o_ps2_kbd_dat_oe     (dev_o_ps2_kbd_dat_oe),
        .i_dev_o_ps2_kbd_dat_out    (dev_o_ps2_kbd_dat_out),
        .i_dev_o_sdio_clk           (dev_o_sdio_clk),
        .i_dev_o_sdio_cmd_o         (dev_o_sdio_cmd_o),
        .i_dev_o_sdio_cmd_oe        (dev_o_sdio_cmd_oe),
        .i_dev_o_sdio_dat_o         (dev_o_sdio_dat_o),
        .i_dev_o_sdio_dat_oe        (dev_o_sdio_dat_oe),
        .i_dev_o_speaker            (dev_o_speaker),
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
        .i_dev_pit_out1_unused      (dev_pit_out1_unused),
        .i_dev_pit_out2             (dev_pit_out2),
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
        .i_bus_valid                (bus_valid),
        .o_bus_ready                (bus_ready),
        .o_bus_busy                 (bus_busy),
        .i_bus_write_enable         (bus_we),
        .i_bus_io_access            (bus_io),
        .i_bus_be_n                 (bus_be_n),
        .i_bus_address              (bus_addr),
        .o_bus_data_read            (bus_rdata),
        .i_bus_data_write           (bus_wdata),
        .o_vga_mem_en_w             (vga_mem_en_w),
        .o_vga_mem_en_r             (vga_mem_en_r),
        .o_vga_mem_addr             (vga_mem_addr),
        .o_vga_mem_data_w           (vga_mem_data_w),
        .i_vga_mem_data_r           (vga_mem_data_r),
        .o_vga_io_en_w              (vga_io_en_w),
        .o_vga_io_en_r              (vga_io_en_r),
        .o_vga_io_addr              (vga_io_addr),
        .o_vga_io_data_w            (vga_io_data_w),
        .i_vga_io_data_r            (vga_io_data_r),
        .o_pci_vga_active           (pci_vga_active),
        .o_pci_vga_rgb              (pci_vga_rgb),
        .o_pci_vga_hsync            (pci_vga_hsync),
        .o_pci_vga_vsync            (pci_vga_vsync),
        .o_bios_addr                (o_openx86_soc_top_bios_addr),
        .o_bios_req                 (o_openx86_soc_top_bios_req),
        .i_bios_rdata               (i_openx86_soc_top_bios_rdata),
        .i_bios_ready               (i_openx86_soc_top_bios_ready),
        .o_bios_we                  (o_openx86_soc_top_bios_we),
        .o_bios_wstrb               (o_openx86_soc_top_bios_wstrb),
        .o_bios_wdata               (o_openx86_soc_top_bios_wdata),
        .o_ext_bios_addr            (o_openx86_soc_top_ext_bios_addr),
        .o_ext_bios_req             (o_openx86_soc_top_ext_bios_req),
        .o_ext_bios_we              (o_openx86_soc_top_ext_bios_we),
        .o_ext_bios_rom             (o_openx86_soc_top_ext_bios_rom),
        .o_ext_bios_wstrb           (o_openx86_soc_top_ext_bios_wstrb),
        .o_ext_bios_wdata           (o_openx86_soc_top_ext_bios_wdata),
        .i_ext_bios_rdata           (i_openx86_soc_top_ext_bios_rdata),
        .i_ext_bios_ready           (i_openx86_soc_top_ext_bios_ready),
        .o_sdram_en                 (o_sdram_en),
        .o_sdram_we                 (o_sdram_we),
        .o_sdram_addr_off           (o_sdram_addr_off),
        .o_sdram_wdata              (o_sdram_wdata),
        .o_sdram_be_n               (o_sdram_be_n),
        .i_sdram_rdata              (i_sdram_rdata),
        .i_sdram_ready              (i_sdram_ready),
        .i_sdram_busy               (i_sdram_busy),
        .o_ps2_kbd_clk_out          (o_ps2_kbd_clk_out),
        .o_ps2_kbd_clk_oe           (o_ps2_kbd_clk_oe),
        .i_ps2_kbd_clk_in           (i_ps2_kbd_clk_in),
        .o_ps2_kbd_dat_out          (o_ps2_kbd_dat_out),
        .o_ps2_kbd_dat_oe           (o_ps2_kbd_dat_oe),
        .i_ps2_kbd_dat_in           (i_ps2_kbd_dat_in),
        .o_ps2_aux_clk_out          (o_ps2_aux_clk_out),
        .o_ps2_aux_clk_oe           (o_ps2_aux_clk_oe),
        .i_ps2_aux_clk_in           (i_ps2_aux_clk_in),
        .o_ps2_aux_dat_out          (o_ps2_aux_dat_out),
        .o_ps2_aux_dat_oe           (o_ps2_aux_dat_oe),
        .i_ps2_aux_dat_in           (i_ps2_aux_dat_in),
        .o_sdio_clk                 (b_sd_nat_clk),
        .o_sdio_cmd_o               (b_sd_cmd_o),
        .o_sdio_cmd_oe              (b_sd_cmd_oe),
        .i_sdio_cmd_i               (b_nat_cmd_i),
        .o_sdio_dat_o               (b_sd_dat_o),
        .o_sdio_dat_oe              (b_sd_dat_oe),
        .i_sdio_dat_i               (b_nat_dat_i),
        .o_pic_intr                 (pic_intr),
        .i_pic_inta                 (pic_inta),
        .i_nmi_ext                  (1'b0),
        .o_nmi                      (nmi_cpu),
        .o_speaker                  (pc_speaker),
        .o_fast_reset               (fast_reset),
        .o_pic_inta_vector          (pic_inta_vector),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    sdcard_4bit_phy u_sdio_phy (
        .i_sd_clk       (b_sd_nat_clk),
        .i_host_cmd_out (b_sd_cmd_o),
        .i_host_cmd_oe  (b_sd_cmd_oe),
        .o_host_cmd_in  (b_nat_cmd_i),
        .i_host_dat_out (b_sd_dat_o),
        .i_host_dat_oe  (b_sd_dat_oe),
        .o_host_dat_in  (b_nat_dat_i),
        .o_sd_clk_pin   (o_sdio_clk),
        .o_sd_cmd_out   (sdio_cmd_out),
        .o_sd_cmd_oe    (sdio_cmd_oe),
        .i_sd_cmd_in    (sdio_cmd_in),
        .o_sd_dat_out   (sdio_dat_out),
        .o_sd_dat_oe    (sdio_dat_oe),
        .i_sd_dat_in    (sdio_dat_in)
    );

    sdram_controller #(
        .CLK_HZ             (50_000_000),
        .T_RP               (2),
        .T_RCD              (2),
        .T_RFC              (7),
        .T_MRD              (2),
        .T_WR               (2),
        .CAS                (2),
        .REFRESH_CYCLES     (390),
        .P_BEHAVIORAL_MEM   (P_BEHAVIORAL_MEM),
        .P_BEHAVIORAL_WORDS (16 * 1024 * 1024 / 4)
    ) u_sdram (
        .clk            (clk),
        .rst_n          (rst_n),
        .i_en           (o_sdram_en),
        .i_we           (o_sdram_we),
        .i_addr_off     (o_sdram_addr_off),
        .i_wdata        (o_sdram_wdata),
        .i_be_n         (o_sdram_be_n),
        .o_rdata        (i_sdram_rdata),
        .o_ready        (i_sdram_ready),
        .o_busy         (i_sdram_busy),
        .o_sdram_clk    (sdram_phy_clk),
        .o_sdram_cke    (sdram_phy_cke),
        .o_sdram_cs_n   (sdram_phy_cs_n),
        .o_sdram_ras_n  (sdram_phy_ras_n),
        .o_sdram_cas_n  (sdram_phy_cas_n),
        .o_sdram_we_n   (sdram_phy_we_n),
        .o_sdram_ba     (sdram_phy_ba),
        .o_sdram_a      (sdram_phy_a),
        .o_sdram_dqm    (sdram_phy_dqm),
        .o_sdram_dq_out (sdram_phy_dq_out),
        .o_sdram_dq_oe  (sdram_phy_dq_oe),
        .i_sdram_dq_in  (io_sdram_dq)
    );

    // VGA Graphics Adapter: bus VRAM writes + VGA I/O decode (see rtl/bus_controller.sv)
    vga_graphics_adapter u_vga (
        .io_en_w    (vga_io_en_w),
        .io_en_r    (vga_io_en_r),
        .io_addr    (vga_io_addr),
        .io_data_w  (vga_io_data_w),
        .io_data_r  (vga_io_data_r),
        .mem_en_w   (vga_mem_en_w),
        .mem_en_r   (vga_mem_en_r),
        .mem_addr   (vga_mem_addr),
        .mem_data_w (vga_mem_data_w),
        .mem_data_r (vga_mem_data_r),
        .vga_hsync  (legacy_hsync),
        .vga_vsync  (legacy_vsync),
        .vga_r      (legacy_r),
        .vga_g      (legacy_g),
        .vga_b      (legacy_b),
        .clk        (clk),
        .rst_n      (rst_n)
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
        .clk           (clk),
        .rst_n         (rst_n),
        .i_cs_n        (dev_cs_pic_m_n),
        .i_rd_n        (dev_rd_pic_m_n),
        .i_wr_n        (dev_wr_pic_m_n),
        .i_a0          (dev_chip_io_addr[0]),
        .i_d           (dev_i_bus_data_write[ 7: 0]),
        .o_d           (dev_r_pic_m),
        .i_ir          (dev_ir_m),
        .i_elcr        (dev_pci_elcr[7: 0]),
        .o_intr        (dev_intr_m),
        .i_inta        (dev_i_pic_inta),
        .o_inta_vector (dev_inta_vector_m)
    );

    chip_8259_pic u_chip_pic_s (
        .clk           (clk),
        .rst_n         (rst_n),
        .i_cs_n        (dev_cs_pic_s_n),
        .i_rd_n        (dev_rd_pic_s_n),
        .i_wr_n        (dev_wr_pic_s_n),
        .i_a0          (dev_chip_io_addr[0]),
        .i_d           (dev_i_bus_data_write[ 7: 0]),
        .o_d           (dev_r_pic_s),
        .i_ir          (dev_pic_slave_ir_merged),
        .i_elcr        (dev_pci_elcr[15: 8]),
        .o_intr        (dev_intr_s),
        .i_inta        (dev_i_pic_inta && dev_pic_cascade_selected),
        .o_inta_vector (dev_inta_vector_s)
    );

    chip_8254_pit #(
        .P_TICK_DIV (P_PIT_TICK_DIV)
    ) u_chip_pit (
        .clk    (clk),
        .rst_n  (rst_n),
        .i_cs_n (dev_cs_pit_n),
        .i_rd_n (dev_rd_pit_n),
        .i_wr_n (dev_wr_pit_n),
        .i_a    (dev_chip_io_addr[ 1: 0]),
        .i_d    (dev_i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_pit),
        .o_out0 (dev_pit_out0),
        .o_out1 (dev_pit_out1_unused),
        .o_out2 (dev_pit_out2)
    );

    chip_i8042_ps2 #(
        .P_USE_REAL_PS2 (P_USE_PS2_PHY),
        .P_CLK_HZ       (LP_PS2_CLK_HZ)
    ) u_chip_ps2 (
        .clk               (clk),
        .rst_n             (rst_n),
        .i_cs_n            (dev_cs_ps2_n),
        .i_rd_n            (dev_rd_ps2_n),
        .i_wr_n            (dev_wr_ps2_n),
        .i_a0              (dev_chip_io_addr[2]),
        .i_d               (dev_i_bus_data_write[ 7: 0]),
        .o_d               (dev_r_ps2),
        .i_kbd_push        (1'b0),
        .i_kbd_data        (8'h0),
        .i_aux_push        (1'b0),
        .i_aux_data        (8'h0),
        .o_kbd_irq         (dev_ps2_kbd_irq),
        .o_aux_irq         (dev_ps2_aux_irq),
        .o_ps2_kbd_clk_out (dev_o_ps2_kbd_clk_out),
        .o_ps2_kbd_clk_oe  (dev_o_ps2_kbd_clk_oe),
        .i_ps2_kbd_clk_in  (dev_i_ps2_kbd_clk_in),
        .o_ps2_kbd_dat_out (dev_o_ps2_kbd_dat_out),
        .o_ps2_kbd_dat_oe  (dev_o_ps2_kbd_dat_oe),
        .i_ps2_kbd_dat_in  (dev_i_ps2_kbd_dat_in),
        .o_ps2_aux_clk_out (dev_o_ps2_aux_clk_out),
        .o_ps2_aux_clk_oe  (dev_o_ps2_aux_clk_oe),
        .i_ps2_aux_clk_in  (dev_i_ps2_aux_clk_in),
        .o_ps2_aux_dat_out (dev_o_ps2_aux_dat_out),
        .o_ps2_aux_dat_oe  (dev_o_ps2_aux_dat_oe),
        .i_ps2_aux_dat_in  (dev_i_ps2_aux_dat_in)
    );

    chip_pc_sysport u_chip_sysport (
        .clk          (clk),
        .rst_n        (rst_n),
        .i_cs_n       (dev_cs_sysport_n),
        .i_rd_n       (dev_rd_sysport_n),
        .i_wr_n       (dev_wr_sysport_n),
        .i_addr       (dev_chip_io_addr),
        .i_d          (dev_i_bus_data_write[ 7: 0]),
        .o_d          (dev_r_sysport),
        .i_pit_out2   (dev_pit_out2),
        .o_a20_en     (dev_sysport_a20_en),
        .o_fast_reset (dev_o_fast_reset),
        .o_speaker    (dev_o_speaker)
    );

    chip_mc146818_rtc #(
        .P_EXT_MEMORY_KB (LP_ENABLE_PCI_VGA ? 16'd11264 : 16'd0)
    ) u_chip_rtc (
        .clk        (clk),
        .rst_n      (rst_n),
        .i_cs_n     (dev_cs_rtc_n),
        .i_rd_n     (dev_rd_rtc_n),
        .i_wr_n     (dev_wr_rtc_n),
        .i_a0       (dev_chip_io_addr[0]),
        .i_d        (dev_i_bus_data_write[ 7: 0]),
        .o_d        (dev_r_rtc),
        .o_rtc_irq  (dev_rtc_irq),
        .o_nmi_mask (dev_rtc_nmi_mask)
    );

    chip_ns16550_com u_chip_com1 (
        .clk       (clk),
        .rst_n     (rst_n),
        .i_cs_n    (dev_cs_com_n),
        .i_rd_n    (dev_rd_com_n),
        .i_wr_n    (dev_wr_com_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (dev_i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0)
    );

    chip_ns16550_com u_chip_com2 (
        .clk       (clk),
        .rst_n     (rst_n),
        .i_cs_n    (dev_cs_com2_n),
        .i_rd_n    (dev_rd_com2_n),
        .i_wr_n    (dev_wr_com2_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (dev_i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com2),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0)
    );

    chip_ns16550_com u_chip_com3 (
        .clk       (clk),
        .rst_n     (rst_n),
        .i_cs_n    (dev_cs_com3_n),
        .i_rd_n    (dev_rd_com3_n),
        .i_wr_n    (dev_wr_com3_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (dev_i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com3),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0)
    );

    chip_ns16550_com u_chip_com4 (
        .clk       (clk),
        .rst_n     (rst_n),
        .i_cs_n    (dev_cs_com4_n),
        .i_rd_n    (dev_rd_com4_n),
        .i_wr_n    (dev_wr_com4_n),
        .i_a       (dev_chip_io_addr[ 2: 0]),
        .i_d       (dev_i_bus_data_write[ 7: 0]),
        .o_d       (dev_r_com4),
        .i_rx_push (1'b0),
        .i_rx_data (8'h0)
    );

    chip_centronics_lpt u_chip_lpt1 (
        .clk    (clk),
        .rst_n  (rst_n),
        .i_cs_n (dev_cs_lpt_n),
        .i_rd_n (dev_rd_lpt_n),
        .i_wr_n (dev_wr_lpt_n),
        .i_a    (dev_chip_io_addr[ 2: 0]),
        .i_d    (dev_i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_lpt)
    );

    chip_centronics_lpt u_chip_lpt2 (
        .clk    (clk),
        .rst_n  (rst_n),
        .i_cs_n (dev_cs_lpt2_n),
        .i_rd_n (dev_rd_lpt2_n),
        .i_wr_n (dev_wr_lpt2_n),
        .i_a    (dev_chip_io_addr[ 2: 0]),
        .i_d    (dev_i_bus_data_write[ 7: 0]),
        .o_d    (dev_r_lpt2)
    );

    ide_controller #(
        .P_SECTOR_BYTES  (512),
        .P_SECTOR_COUNT  (P_DISK_SECTOR_COUNT),
        .P_USE_SDIO_DISK (P_USE_SDIO_DISK),
        .P_ENABLE_DMA    (1'b1)
    ) u_ide (
        .i_cs_n                            (dev_cs_ide_n),
        .i_rd_n                            (dev_rd_ide_n),
        .i_wr_n                            (dev_wr_ide_n),
        .i_addr                            (dev_pci_ide_addr),
        .i_wdata                           (dev_i_bus_data_write[15: 0]),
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
        .o_ide_controller_phy_sdio_clk     (dev_o_sdio_clk),
        .o_ide_controller_phy_sdio_cmd_out (dev_o_sdio_cmd_o),
        .o_ide_controller_phy_sdio_cmd_oe  (dev_o_sdio_cmd_oe),
        .i_ide_controller_phy_sdio_cmd_in  (dev_i_sdio_cmd_i),
        .o_ide_controller_phy_sdio_dat_out (dev_o_sdio_dat_o),
        .o_ide_controller_phy_sdio_dat_oe  (dev_o_sdio_dat_oe),
        .i_ide_controller_phy_sdio_dat_in  (dev_i_sdio_dat_i),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

    pci_host_bridge u_pci_host_bridge (
        .i_cs_n      (dev_cs_pci_n),
        .i_rd_n      (dev_rd_pci_n),
        .i_wr_n      (dev_wr_pci_n),
        .i_port      (dev_chip_io_addr[2: 0]),
        .i_be_n      (dev_i_bus_be_n),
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
        .i_mem_rdata         (dev_i_sdram_rdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    generate
        if (LP_ENABLE_PCI_VGA) begin : g_pci_vga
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
                .i_vram_rdata   (dev_i_sdram_rdata),
                .o_rgb          (dev_o_pci_vga_rgb),
                .o_hsync        (dev_o_pci_vga_hsync),
                .o_vsync        (dev_o_pci_vga_vsync),
                .o_underflow    (),
                .o_vbe_enabled  (dev_o_pci_vga_active),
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
            assign dev_o_pci_vga_active = 1'b0;
            assign dev_o_pci_vga_rgb = 24'h0;
            assign dev_o_pci_vga_hsync = 1'b1;
            assign dev_o_pci_vga_vsync = 1'b1;
        end
    endgenerate

endmodule
