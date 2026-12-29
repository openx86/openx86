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
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  OpenX86 SoC top integrating the CPU, memory, bus controller, chipset, VGA,
//  PS/2, IDE and SD peripherals.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_ps2_kbd_clk_in, i_ps2_kbd_dat_in,
//  i_ps2_aux_clk_in, i_ps2_aux_dat_in, i_openx86_soc_top_phy_flash_d,
//  i_openx86_soc_top_phy_flash_ready, i_openx86_soc_top_flash_bios_grant,
//  among others.
//
//  The output interface includes o_vga_hsync, o_vga_vsync, o_vga_r, o_vga_g,
//  o_vga_b, o_ps2_kbd_clk_out, o_ps2_kbd_clk_oe, among others.
//
//  The bidirectional interface includes io_sdio_cmd, io_sdio_dat and
//  io_sdram_dq.
//
//  Continuous assignments include o_sdram_clk = sdram_phy_clk; o_sdram_cke =
//  sdram_phy_cke; o_sdram_cs_n = sdram_phy_cs_n; o_sdram_ras_n =
//  sdram_phy_ras_n; o_sdram_cas_n = sdram_phy_cas_n.
//
//  The module instantiates cpu_top (u_cpu), soc_bus_bridge (u_cpu_bridge),
//  bus_controller (u_bus_controller), floppy_flash_media (u_media),
//  parallel_nor_flash (u_flash), sdcard_4bit_phy (u_sdio_phy),
//  sdram_controller (u_sdram) and vga_graphics_adapter (u_vga).
//
//  Interface control equations include o_openx86_soc_top_flash_ready =
//  nor_ready; o_openx86_soc_top_flash_ready = 1'b1.
// ============================================================================

// ============================================================================
// Minimal SoC: cpu_top connects only to bus_controller; SDRAM/ROM/VGA/chipset are decoded and driven by the bus controller
// ============================================================================

module openx86_soc_top #(
    parameter bit P_USE_SDIO_DISK     = 1'b0,
    parameter bit P_USE_PS2_PHY       = 1'b1,
    parameter bit P_BEHAVIORAL_MEM    = 1'b1,
    parameter int P_DISK_SECTOR_COUNT = 2880,
    parameter bit P_ENABLE_FLOPPY = 1'b0,
    parameter int P_FLASH_ACCESS_CYCLES = 8,
    parameter int P_FLASH_RESET_CYCLES = 2_500,
    parameter int P_FLASH_TIMEOUT_CYCLES = 225_000_000,
    parameter logic [22: 0] P_FLOPPY_IMAGE_BASE = 23'h01_0000,
    parameter logic [22: 0] P_FLOPPY_JOURNAL_BASE = 23'h23_0000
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

    output logic [22: 0] o_openx86_soc_top_phy_flash_addr,
    output logic [7: 0]  o_openx86_soc_top_phy_flash_d,
    output logic         o_openx86_soc_top_phy_flash_d_oe,
    input  logic [7: 0]  i_openx86_soc_top_phy_flash_d,
    input  logic         i_openx86_soc_top_phy_flash_ready,
    output logic         o_openx86_soc_top_phy_flash_ce_n,
    output logic         o_openx86_soc_top_phy_flash_oe_n,
    output logic         o_openx86_soc_top_phy_flash_we_n,
    output logic         o_openx86_soc_top_phy_flash_rst_n,
    output logic         o_openx86_soc_top_phy_flash_wp_n,
    output logic         o_openx86_soc_top_flash_ready,
    input  logic         i_openx86_soc_top_flash_bios_grant,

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
    logic         floppy_req, floppy_we, floppy_ready, floppy_present, floppy_writable;
    logic         floppy_done, floppy_error, floppy_byte_we;
    logic [12: 0] floppy_lba;
    logic [ 8: 0] floppy_byte_addr;
    logic [ 7: 0] floppy_wdata, floppy_rdata;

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

    bus_controller #(
        .USE_SDIO_DISK       (P_USE_SDIO_DISK),
        .USE_REAL_PS2        (P_USE_PS2_PHY),
        .P_DISK_SECTOR_COUNT (P_DISK_SECTOR_COUNT),
        .P_ENABLE_FLOPPY     (P_ENABLE_FLOPPY),
        .P_ENABLE_PCI_VGA    (1'b1)
    ) u_bus_controller (
        .i_bus_valid        (bus_valid),
        .o_bus_ready        (bus_ready),
        .o_bus_busy         (bus_busy),
        .i_bus_write_enable (bus_we),
        .i_bus_io_access    (bus_io),
        .i_bus_be_n         (bus_be_n),
        .i_bus_address      (bus_addr),
        .o_bus_data_read    (bus_rdata),
        .i_bus_data_write   (bus_wdata),
        .o_vga_mem_en_w     (vga_mem_en_w),
        .o_vga_mem_en_r     (vga_mem_en_r),
        .o_vga_mem_addr     (vga_mem_addr),
        .o_vga_mem_data_w   (vga_mem_data_w),
        .i_vga_mem_data_r   (vga_mem_data_r),
        .o_vga_io_en_w      (vga_io_en_w),
        .o_vga_io_en_r      (vga_io_en_r),
        .o_vga_io_addr      (vga_io_addr),
        .o_vga_io_data_w    (vga_io_data_w),
        .i_vga_io_data_r    (vga_io_data_r),
        .o_pci_vga_active   (pci_vga_active),
        .o_pci_vga_rgb      (pci_vga_rgb),
        .o_pci_vga_hsync    (pci_vga_hsync),
        .o_pci_vga_vsync    (pci_vga_vsync),
        .o_bios_addr        (o_openx86_soc_top_bios_addr),
        .o_bios_req         (o_openx86_soc_top_bios_req),
        .i_bios_rdata       (i_openx86_soc_top_bios_rdata),
        .i_bios_ready       (i_openx86_soc_top_bios_ready),
        .o_bios_we          (o_openx86_soc_top_bios_we),
        .o_bios_wstrb       (o_openx86_soc_top_bios_wstrb),
        .o_bios_wdata       (o_openx86_soc_top_bios_wdata),
        .o_ext_bios_addr    (o_openx86_soc_top_ext_bios_addr),
        .o_ext_bios_req     (o_openx86_soc_top_ext_bios_req),
        .o_ext_bios_we      (o_openx86_soc_top_ext_bios_we),
        .o_ext_bios_rom     (o_openx86_soc_top_ext_bios_rom),
        .o_ext_bios_wstrb   (o_openx86_soc_top_ext_bios_wstrb),
        .o_ext_bios_wdata   (o_openx86_soc_top_ext_bios_wdata),
        .i_ext_bios_rdata   (i_openx86_soc_top_ext_bios_rdata),
        .i_ext_bios_ready   (i_openx86_soc_top_ext_bios_ready),
        .o_sdram_en         (o_sdram_en),
        .o_sdram_we         (o_sdram_we),
        .o_sdram_addr_off   (o_sdram_addr_off),
        .o_sdram_wdata      (o_sdram_wdata),
        .o_sdram_be_n       (o_sdram_be_n),
        .i_sdram_rdata      (i_sdram_rdata),
        .i_sdram_ready      (i_sdram_ready),
        .i_sdram_busy       (i_sdram_busy),
        .o_ps2_kbd_clk_out  (o_ps2_kbd_clk_out),
        .o_ps2_kbd_clk_oe   (o_ps2_kbd_clk_oe),
        .i_ps2_kbd_clk_in   (i_ps2_kbd_clk_in),
        .o_ps2_kbd_dat_out  (o_ps2_kbd_dat_out),
        .o_ps2_kbd_dat_oe   (o_ps2_kbd_dat_oe),
        .i_ps2_kbd_dat_in   (i_ps2_kbd_dat_in),
        .o_ps2_aux_clk_out  (o_ps2_aux_clk_out),
        .o_ps2_aux_clk_oe   (o_ps2_aux_clk_oe),
        .i_ps2_aux_clk_in   (i_ps2_aux_clk_in),
        .o_ps2_aux_dat_out  (o_ps2_aux_dat_out),
        .o_ps2_aux_dat_oe   (o_ps2_aux_dat_oe),
        .i_ps2_aux_dat_in   (i_ps2_aux_dat_in),
        .o_sdio_clk         (b_sd_nat_clk),
        .o_sdio_cmd_o       (b_sd_cmd_o),
        .o_sdio_cmd_oe      (b_sd_cmd_oe),
        .i_sdio_cmd_i       (b_nat_cmd_i),
        .o_sdio_dat_o       (b_sd_dat_o),
        .o_sdio_dat_oe      (b_sd_dat_oe),
        .i_sdio_dat_i       (b_nat_dat_i),
        .o_pic_intr         (pic_intr),
        .i_pic_inta         (pic_inta),
        .o_floppy_req       (floppy_req),
        .o_floppy_we        (floppy_we),
        .o_floppy_lba       (floppy_lba),
        .i_floppy_ready     (floppy_ready),
        .i_floppy_present   (floppy_present),
        .i_floppy_writable  (floppy_writable),
        .i_floppy_done      (floppy_done),
        .i_floppy_error     (floppy_error),
        .o_floppy_byte_addr (floppy_byte_addr),
        .o_floppy_byte_we   (floppy_byte_we),
        .o_floppy_wdata     (floppy_wdata),
        .i_floppy_rdata     (floppy_rdata),
        .i_nmi_ext          (1'b0),
        .o_nmi              (nmi_cpu),
        .o_speaker          (pc_speaker),
        .o_fast_reset       (fast_reset),
        .o_pic_inta_vector  (pic_inta_vector),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    generate
        if (P_ENABLE_FLOPPY) begin : g_floppy
            localparam logic [22: 0] LP_JOURNAL_END = P_FLOPPY_JOURNAL_BASE + 23'h5A_0000;
            logic         nor_req, nor_ready, nor_writable, nor_done, nor_error;
            logic [ 1: 0] nor_op;
            logic [22: 0] nor_addr;
            logic [ 7: 0] nor_wdata, nor_rdata;
            // Hold off the floppy NOR controller while the board BIOS reader owns the pins.
            logic         nor_ready_arb;
            assign nor_ready_arb = nor_ready && !i_openx86_soc_top_flash_bios_grant;

            floppy_flash_media #(
                .P_IMAGE_BASE   (P_FLOPPY_IMAGE_BASE),
                .P_JOURNAL_BASE (P_FLOPPY_JOURNAL_BASE)
            ) u_media (
                .i_req          (floppy_req),
                .i_we           (floppy_we),
                .i_lba          (floppy_lba),
                .o_ready        (floppy_ready),
                .o_present      (floppy_present),
                .o_writable     (floppy_writable),
                .o_done         (floppy_done),
                .o_error        (floppy_error),
                .i_byte_addr    (floppy_byte_addr),
                .i_byte_we      (floppy_byte_we),
                .i_wdata        (floppy_wdata),
                .o_rdata        (floppy_rdata),
                .o_nor_req      (nor_req),
                .o_nor_op       (nor_op),
                .o_nor_addr     (nor_addr),
                .o_nor_wdata    (nor_wdata),
                .i_nor_ready    (nor_ready_arb),
                .i_nor_writable (nor_writable),
                .i_nor_done     (nor_done),
                .i_nor_error    (nor_error),
                .i_nor_rdata    (nor_rdata),
                .clk            (clk),
                .rst_n          (rst_n)
            );

            parallel_nor_flash #(
                .P_ACCESS_CYCLES  (P_FLASH_ACCESS_CYCLES),
                .P_RESET_CYCLES   (P_FLASH_RESET_CYCLES),
                .P_TIMEOUT_CYCLES (P_FLASH_TIMEOUT_CYCLES),
                .P_WRITE_BASE     (P_FLOPPY_JOURNAL_BASE),
                .P_WRITE_END      (LP_JOURNAL_END)
            ) u_flash (
                .i_req                          (nor_req),
                .i_op                           (nor_op),
                .i_addr                         (nor_addr),
                .i_wdata                        (nor_wdata),
                .o_ready                        (nor_ready),
                .o_writable                     (nor_writable),
                .o_done                         (nor_done),
                .o_error                        (nor_error),
                .o_rdata                        (nor_rdata),
                .o_parallel_nor_flash_phy_addr  (o_openx86_soc_top_phy_flash_addr),
                .o_parallel_nor_flash_phy_d     (o_openx86_soc_top_phy_flash_d),
                .o_parallel_nor_flash_phy_d_oe  (o_openx86_soc_top_phy_flash_d_oe),
                .i_parallel_nor_flash_phy_d     (i_openx86_soc_top_phy_flash_d),
                .i_parallel_nor_flash_phy_ready (i_openx86_soc_top_phy_flash_ready),
                .o_parallel_nor_flash_phy_ce_n  (o_openx86_soc_top_phy_flash_ce_n),
                .o_parallel_nor_flash_phy_oe_n  (o_openx86_soc_top_phy_flash_oe_n),
                .o_parallel_nor_flash_phy_we_n  (o_openx86_soc_top_phy_flash_we_n),
                .o_parallel_nor_flash_phy_rst_n (o_openx86_soc_top_phy_flash_rst_n),
                .o_parallel_nor_flash_phy_wp_n  (o_openx86_soc_top_phy_flash_wp_n),
                .clk                            (clk),
                .rst_n                          (rst_n)
            );
            assign o_openx86_soc_top_flash_ready = nor_ready;
        end else begin : g_no_floppy
            assign floppy_ready                     = 1'b1;
            assign floppy_present                   = 1'b0;
            assign floppy_writable                  = 1'b0;
            assign floppy_done                      = 1'b0;
            assign floppy_error                     = 1'b0;
            assign floppy_rdata                     = 8'hFF;
            assign o_openx86_soc_top_phy_flash_addr  = 23'd0;
            assign o_openx86_soc_top_phy_flash_d     = 8'hFF;
            assign o_openx86_soc_top_phy_flash_d_oe  = 1'b0;
            assign o_openx86_soc_top_phy_flash_ce_n  = 1'b1;
            assign o_openx86_soc_top_phy_flash_oe_n  = 1'b1;
            assign o_openx86_soc_top_phy_flash_we_n  = 1'b1;
            assign o_openx86_soc_top_phy_flash_rst_n = 1'b0;
            assign o_openx86_soc_top_phy_flash_wp_n  = 1'b0;
            assign o_openx86_soc_top_flash_ready     = 1'b1;
        end

    endgenerate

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

endmodule
