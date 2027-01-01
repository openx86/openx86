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
//  File       : soc_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  OpenX86 SoC integration and bus device instantiation.
// ----------------------------------------------------------------------------
//  Description:
//  Connects the CPU and bus bridge to the chipset, SDRAM, legacy VGA and
//  board interfaces. The chipset owns the device selection, responses,
//  interrupts and DMA requests.
//  Device clocks and resets use the SoC clock and reset. Physical SDRAM
//  and SDIO signals are connected to the board ports here.
// ============================================================================

module soc_top #(
    parameter bit P_USE_SDIO_DISK     = 1'b0, // Selects the SDIO disk interface
    parameter bit P_USE_PS2_PHY       = 1'b1, // Selects the PS/2 PHY implementation
    parameter bit P_BEHAVIORAL_MEM    = 1'b1, // Selects behavioral memory for simulation
    parameter int P_DISK_SECTOR_COUNT = 2880, // Number of disk sectors
    parameter int P_CLK_HZ            = 50_000_000, // Clock frequency in Hz
    parameter int P_PS2_CLK_HZ        = P_CLK_HZ, // PS/2 clock frequency in Hz
    parameter int P_RTC_CLK_HZ        = P_CLK_HZ, // RTC clock frequency in Hz
    parameter int P_PIT_TICK_DIV      = (P_CLK_HZ < 1_193_182) ? 1 : (P_CLK_HZ + 596_591) / 1_193_182, // Clock division factor for PIT tick
    parameter bit P_ENABLE_PCI_VGA    = 1'b1 // Enables PCI VGA support
) (
    // =========================
    // VGA: RGB444 + sync
    // =========================
    output logic         o_soc_top_phy_vga_hsync, // VGA horizontal sync
    output logic         o_soc_top_phy_vga_vsync, // VGA vertical sync
    output logic [3: 0]  o_soc_top_phy_vga_r, // VGA red channel
    output logic [3: 0]  o_soc_top_phy_vga_g, // VGA green channel
    output logic [3: 0]  o_soc_top_phy_vga_b, // VGA blue channel
    output logic [23: 0] o_soc_top_phy_vga_rgb, // VGA RGB
    // =========================
    // PS/2: open-drain; each line has (output data, output enable, bus readback)
    // =========================
    output logic         o_soc_top_phy_ps2_kbd_clk_out, // PS/2 keyboard clock out
    output logic         o_soc_top_phy_ps2_kbd_clk_oe, // PS/2 keyboard clock output enable
    input  logic         i_soc_top_phy_ps2_kbd_clk_in, // PS/2 keyboard clock in
    output logic         o_soc_top_phy_ps2_kbd_dat_out, // PS/2 keyboard data out
    output logic         o_soc_top_phy_ps2_kbd_dat_oe, // PS/2 keyboard data output enable
    input  logic         i_soc_top_phy_ps2_kbd_dat_in, // PS/2 keyboard data in
    output logic         o_soc_top_phy_ps2_aux_clk_out, // PS/2 auxiliary clock out
    output logic         o_soc_top_phy_ps2_aux_clk_oe, // PS/2 auxiliary clock output enable
    input  logic         i_soc_top_phy_ps2_aux_clk_in, // PS/2 auxiliary clock in
    output logic         o_soc_top_phy_ps2_aux_dat_out, // PS/2 auxiliary data out
    output logic         o_soc_top_phy_ps2_aux_dat_oe, // PS/2 auxiliary data output enable
    input  logic         i_soc_top_phy_ps2_aux_dat_in, // PS/2 auxiliary data in
    // =========================
    // SDIO / SD 4-bit (IDE channel; PHY on-chip)
    // =========================
    output logic         o_soc_top_phy_sdio_clk, // SDIO clock
    inout  logic         b_soc_top_phy_sdio_cmd, // SDIO command
    inout  logic [3: 0]  b_soc_top_phy_sdio_dat, // SDIO data
    // =========================
    // SDRAM physical interface (x16 device)
    // =========================
    output logic         o_soc_top_phy_sdram_clk, // SDRAM clock
    output logic         o_soc_top_phy_sdram_cke, // SDRAM clock enable
    output logic         o_soc_top_phy_sdram_cs_n, // SDRAM chip select (active-low)
    output logic         o_soc_top_phy_sdram_ras_n, // SDRAM row address strobe (active-low)
    output logic         o_soc_top_phy_sdram_cas_n, // SDRAM column address strobe (active-low)
    output logic         o_soc_top_phy_sdram_we_n, // SDRAM write enable (active-low)
    output logic [1: 0]  o_soc_top_phy_sdram_ba, // SDRAM bank address
    output logic [12: 0] o_soc_top_phy_sdram_a, // SDRAM address
    output logic [1: 0]  o_soc_top_phy_sdram_dqm, // SDRAM data mask
    inout  logic [15: 0] b_soc_top_phy_sdram_dq, // SDRAM data bus
    // =========================
    // external system BIOS and VGA option ROM shadow interfaces
    // =========================
    output logic [16: 0] o_soc_top_bios_addr, // BIOS address
    output logic         o_soc_top_bios_req, // BIOS request
    output logic         o_soc_top_bios_we, // BIOS write enable
    output logic [3: 0]  o_soc_top_bios_wstrb, // BIOS write byte strobes
    output logic [31: 0] o_soc_top_bios_wdata, // BIOS write data
    input  logic [31: 0] i_soc_top_bios_rdata, // BIOS read data
    input  logic         i_soc_top_bios_ready, // Indicates readiness for BIOS
    output logic [16: 0] o_soc_top_ext_bios_addr, // External BIOS address
    output logic         o_soc_top_ext_bios_req, // External BIOS request
    output logic         o_soc_top_ext_bios_we, // External BIOS write enable
    output logic         o_soc_top_ext_bios_rom, // External BIOS ROM
    output logic [3: 0]  o_soc_top_ext_bios_wstrb, // External BIOS write byte strobes
    output logic [31: 0] o_soc_top_ext_bios_wdata, // External BIOS write data
    input  logic [31: 0] i_soc_top_ext_bios_rdata, // External BIOS read data
    input  logic         i_soc_top_ext_bios_ready, // Indicates readiness for external BIOS
    // =========================
    // board-level clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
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
    assign o_soc_top_phy_vga_hsync = pci_vga_active ? pci_vga_hsync : legacy_hsync;
    assign o_soc_top_phy_vga_vsync = pci_vga_active ? pci_vga_vsync : legacy_vsync;
    assign o_soc_top_phy_vga_rgb = pci_vga_active ? pci_vga_rgb : {legacy_r, legacy_r, legacy_g, legacy_g, legacy_b, legacy_b};
    assign o_soc_top_phy_vga_r = o_soc_top_phy_vga_rgb[23:20];
    assign o_soc_top_phy_vga_g = o_soc_top_phy_vga_rgb[15:12];
    assign o_soc_top_phy_vga_b = o_soc_top_phy_vga_rgb[7:4];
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
    logic        cpu_mio_n;
    logic        cpu_blast_n;
    logic        cpu_bready_n;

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
        .o_mio_n       (cpu_mio_n),
        .o_blast_n     (cpu_blast_n),
        .i_bready_n    (cpu_bready_n),
        .i_intr        (pic_intr),
        .i_inta_vector (pic_inta_vector),
        .o_inta        (pic_inta),
        .i_nmi         (nmi_cpu),
        .clk           (clk),
        .rst_n         (rst_n)
    );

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
    assign b_soc_top_phy_sdram_dq = sdram_phy_dq_oe ? sdram_phy_dq_out : 16'hZZZZ;

    // SDRAM command/address pins connect directly to the board-level package
    assign o_soc_top_phy_sdram_clk   = sdram_phy_clk;
    assign o_soc_top_phy_sdram_cke   = sdram_phy_cke;
    assign o_soc_top_phy_sdram_cs_n  = sdram_phy_cs_n;
    assign o_soc_top_phy_sdram_ras_n = sdram_phy_ras_n;
    assign o_soc_top_phy_sdram_cas_n = sdram_phy_cas_n;
    assign o_soc_top_phy_sdram_we_n  = sdram_phy_we_n;
    assign o_soc_top_phy_sdram_ba    = sdram_phy_ba;
    assign o_soc_top_phy_sdram_a     = sdram_phy_a;
    assign o_soc_top_phy_sdram_dqm   = sdram_phy_dqm;

    // SDIO CMD/DAT: tri-stated at the top level to meet synthesis structural requirements for inout ports
    assign b_soc_top_phy_sdio_cmd = sdio_cmd_oe ? sdio_cmd_out : 1'bz;
    assign sdio_cmd_in = b_soc_top_phy_sdio_cmd;
    assign b_soc_top_phy_sdio_dat = sdio_dat_oe ? sdio_dat_out : 4'bzzzz;
    assign sdio_dat_in = b_soc_top_phy_sdio_dat;

    soc_chipset #(
        .P_USE_SDIO_DISK     (P_USE_SDIO_DISK),
        .P_USE_PS2_PHY       (P_USE_PS2_PHY),
        .P_CLK_HZ            (P_CLK_HZ),
        .P_PS2_CLK_HZ        (P_PS2_CLK_HZ),
        .P_RTC_CLK_HZ        (P_RTC_CLK_HZ),
        .P_DISK_SECTOR_COUNT (P_DISK_SECTOR_COUNT),
        .P_PIT_TICK_DIV      (P_PIT_TICK_DIV),
        .P_ENABLE_PCI_VGA    (P_ENABLE_PCI_VGA)
    ) u_chipset (
        .i_bus_address                     (bus_addr),
        .i_bus_data_write                  (bus_wdata),
        .o_bus_data_read                   (bus_rdata),
        .i_bus_valid                       (bus_valid),
        .i_bus_write_enable                (bus_we),
        .i_bus_io_access                   (bus_io),
        .i_bus_be_n                        (bus_be_n),
        .o_bus_ready                       (bus_ready),
        .o_bus_busy                        (bus_busy),
        .i_bios_rdata                      (i_soc_top_bios_rdata),
        .i_bios_ready                      (i_soc_top_bios_ready),
        .o_bios_addr                       (o_soc_top_bios_addr),
        .o_bios_req                        (o_soc_top_bios_req),
        .o_bios_we                         (o_soc_top_bios_we),
        .o_bios_wstrb                      (o_soc_top_bios_wstrb),
        .o_bios_wdata                      (o_soc_top_bios_wdata),
        .i_ext_bios_rdata                  (i_soc_top_ext_bios_rdata),
        .i_ext_bios_ready                  (i_soc_top_ext_bios_ready),
        .o_ext_bios_addr                   (o_soc_top_ext_bios_addr),
        .o_ext_bios_req                    (o_soc_top_ext_bios_req),
        .o_ext_bios_rom                    (o_soc_top_ext_bios_rom),
        .o_ext_bios_we                     (o_soc_top_ext_bios_we),
        .o_ext_bios_wstrb                  (o_soc_top_ext_bios_wstrb),
        .o_ext_bios_wdata                  (o_soc_top_ext_bios_wdata),
        .i_sdram_rdata                     (i_sdram_rdata),
        .i_sdram_ready                     (i_sdram_ready),
        .i_sdram_busy                      (i_sdram_busy),
        .o_sdram_en                        (o_sdram_en),
        .o_sdram_we                        (o_sdram_we),
        .o_sdram_addr_off                  (o_sdram_addr_off),
        .o_sdram_wdata                     (o_sdram_wdata),
        .o_sdram_be_n                      (o_sdram_be_n),
        .o_vga_mem_en_w                    (vga_mem_en_w),
        .o_vga_mem_en_r                    (vga_mem_en_r),
        .o_vga_mem_addr                    (vga_mem_addr),
        .o_vga_mem_data_w                  (vga_mem_data_w),
        .i_vga_mem_data_r                  (vga_mem_data_r),
        .o_vga_io_en_w                     (vga_io_en_w),
        .o_vga_io_en_r                     (vga_io_en_r),
        .o_vga_io_addr                     (vga_io_addr),
        .o_vga_io_data_w                   (vga_io_data_w),
        .i_vga_io_data_r                   (vga_io_data_r),
        .o_pci_vga_active                  (pci_vga_active),
        .o_soc_chipset_phy_pci_vga_rgb     (pci_vga_rgb),
        .o_soc_chipset_phy_pci_vga_hsync   (pci_vga_hsync),
        .o_soc_chipset_phy_pci_vga_vsync   (pci_vga_vsync),
        .o_soc_chipset_phy_ps2_kbd_clk_out (o_soc_top_phy_ps2_kbd_clk_out),
        .o_soc_chipset_phy_ps2_kbd_clk_oe  (o_soc_top_phy_ps2_kbd_clk_oe),
        .i_soc_chipset_phy_ps2_kbd_clk_in  (i_soc_top_phy_ps2_kbd_clk_in),
        .o_soc_chipset_phy_ps2_kbd_dat_out (o_soc_top_phy_ps2_kbd_dat_out),
        .o_soc_chipset_phy_ps2_kbd_dat_oe  (o_soc_top_phy_ps2_kbd_dat_oe),
        .i_soc_chipset_phy_ps2_kbd_dat_in  (i_soc_top_phy_ps2_kbd_dat_in),
        .o_soc_chipset_phy_ps2_aux_clk_out (o_soc_top_phy_ps2_aux_clk_out),
        .o_soc_chipset_phy_ps2_aux_clk_oe  (o_soc_top_phy_ps2_aux_clk_oe),
        .i_soc_chipset_phy_ps2_aux_clk_in  (i_soc_top_phy_ps2_aux_clk_in),
        .o_soc_chipset_phy_ps2_aux_dat_out (o_soc_top_phy_ps2_aux_dat_out),
        .o_soc_chipset_phy_ps2_aux_dat_oe  (o_soc_top_phy_ps2_aux_dat_oe),
        .i_soc_chipset_phy_ps2_aux_dat_in  (i_soc_top_phy_ps2_aux_dat_in),
        .o_soc_chipset_phy_clk             (b_sd_nat_clk),
        .o_soc_chipset_phy_cmd_o           (b_sd_cmd_o),
        .o_soc_chipset_phy_cmd_oe          (b_sd_cmd_oe),
        .i_soc_chipset_phy_cmd_i           (b_nat_cmd_i),
        .o_soc_chipset_phy_dat_o           (b_sd_dat_o),
        .o_soc_chipset_phy_dat_oe          (b_sd_dat_oe),
        .i_soc_chipset_phy_dat_i           (b_nat_dat_i),
        .o_pic_intr                        (pic_intr),
        .i_pic_inta                        (pic_inta),
        .i_nmi_ext                         (1'b0),
        .o_nmi                             (nmi_cpu),
        .o_speaker                         (pc_speaker),
        .o_fast_reset                      (fast_reset),
        .o_pic_inta_vector                 (pic_inta_vector),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

    sdcard_4bit_phy u_sdio_phy (
        .i_sd_clk                  (b_sd_nat_clk),
        .i_host_cmd_out            (b_sd_cmd_o),
        .i_host_cmd_oe             (b_sd_cmd_oe),
        .o_host_cmd_in             (b_nat_cmd_i),
        .i_host_dat_out            (b_sd_dat_o),
        .i_host_dat_oe             (b_sd_dat_oe),
        .o_host_dat_in             (b_nat_dat_i),
        .o_sdcard_4bit_phy_clk     (o_soc_top_phy_sdio_clk),
        .o_sdcard_4bit_phy_cmd_out (sdio_cmd_out),
        .o_sdcard_4bit_phy_cmd_oe  (sdio_cmd_oe),
        .i_sdcard_4bit_phy_cmd_in  (sdio_cmd_in),
        .o_sdcard_4bit_phy_dat_out (sdio_dat_out),
        .o_sdcard_4bit_phy_dat_oe  (sdio_dat_oe),
        .i_sdcard_4bit_phy_dat_in  (sdio_dat_in)
    );

    sdram_controller #(
        .P_CLK_HZ           (P_CLK_HZ),
        .P_BEHAVIORAL_MEM   (P_BEHAVIORAL_MEM),
        .P_BEHAVIORAL_WORDS (16 * 1024 * 1024 / 4)
    ) u_sdram (
        .i_en                          (o_sdram_en),
        .i_we                          (o_sdram_we),
        .i_addr_off                    (o_sdram_addr_off),
        .i_wdata                       (o_sdram_wdata),
        .i_be_n                        (o_sdram_be_n),
        .o_rdata                       (i_sdram_rdata),
        .o_ready                       (i_sdram_ready),
        .o_busy                        (i_sdram_busy),
        .o_sdram_controller_phy_clk    (sdram_phy_clk),
        .o_sdram_controller_phy_cke    (sdram_phy_cke),
        .o_sdram_controller_phy_cs_n   (sdram_phy_cs_n),
        .o_sdram_controller_phy_ras_n  (sdram_phy_ras_n),
        .o_sdram_controller_phy_cas_n  (sdram_phy_cas_n),
        .o_sdram_controller_phy_we_n   (sdram_phy_we_n),
        .o_sdram_controller_phy_ba     (sdram_phy_ba),
        .o_sdram_controller_phy_a      (sdram_phy_a),
        .o_sdram_controller_phy_dqm    (sdram_phy_dqm),
        .o_sdram_controller_phy_dq_out (sdram_phy_dq_out),
        .o_sdram_controller_phy_dq_oe  (sdram_phy_dq_oe),
        .i_sdram_controller_phy_dq_in  (b_soc_top_phy_sdram_dq),
        .clk                           (clk),
        .rst_n                         (rst_n)
    );

    // VGA Graphics Adapter: bus VRAM writes + VGA I/O decode (see rtl/bus/bus_controller.sv)
    vga_graphics_adapter u_vga (
        .i_io_en_w                        (vga_io_en_w),
        .i_io_en_r                        (vga_io_en_r),
        .i_io_addr                        (vga_io_addr),
        .i_io_data_w                      (vga_io_data_w),
        .o_io_data_r                      (vga_io_data_r),
        .i_mem_en_w                       (vga_mem_en_w),
        .i_mem_en_r                       (vga_mem_en_r),
        .i_mem_addr                       (vga_mem_addr),
        .i_mem_data_w                     (vga_mem_data_w),
        .o_mem_data_r                     (vga_mem_data_r),
        .o_vga_graphics_adapter_phy_hsync (legacy_hsync),
        .o_vga_graphics_adapter_phy_vsync (legacy_vsync),
        .o_vga_graphics_adapter_phy_r     (legacy_r),
        .o_vga_graphics_adapter_phy_g     (legacy_g),
        .o_vga_graphics_adapter_phy_b     (legacy_b),
        .clk                              (clk),
        .rst_n                            (rst_n)
    );

endmodule
