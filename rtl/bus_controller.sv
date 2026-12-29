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
//  File       : bus_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CPU bus decoding, peripheral response selection and SDRAM arbitration.
// ----------------------------------------------------------------------------
//  Description:
//  Decodes memory and I/O accesses and drives device interfaces exposed to
//  the SoC top. Routes PCI configuration and interrupt requests through the
//  PCI routers and cascaded PIC interface. Tracks outstanding SDRAM requests
//  until completion and returns ready or busy to the CPU bridge.
// ============================================================================

module bus_controller #(
    // =========================
    // Parameters
    // =========================
    parameter bit         P_ENABLE_PCI_VGA = 1'b0
) (
    // =========================
    // CPU bus interface
    // =========================
    input  logic [31: 0] i_bus_address,
    input  logic [31: 0] i_bus_data_write,
    output logic [31: 0] o_bus_data_read,
    input  logic         i_bus_valid,
    input  logic         i_bus_write_enable,
    input  logic         i_bus_io_access,
    input  logic [3: 0]  i_bus_be_n,
    output logic         o_bus_ready,
    output logic         o_bus_busy,

    // =========================
    // BIOS ROM interface
    // =========================
    input  logic [31: 0] i_bios_rdata,
    input  logic         i_bios_ready,
    output logic [16: 0] o_bios_addr,
    output logic         o_bios_req,
    output logic         o_bios_we,
    output logic [ 3: 0] o_bios_wstrb,
    output logic [31: 0] o_bios_wdata,

    // =========================
    // Extended BIOS ROM interface
    // =========================
    input  logic [31: 0] i_ext_bios_rdata,
    input  logic         i_ext_bios_ready,
    output logic [16: 0] o_ext_bios_addr,
    output logic         o_ext_bios_req,
    output logic         o_ext_bios_rom,
    output logic         o_ext_bios_we,
    output logic [3: 0]  o_ext_bios_wstrb,
    output logic [31: 0] o_ext_bios_wdata,

    // =========================
    // SDRAM interface
    // =========================
    input  logic [31: 0] i_sdram_rdata,
    input  logic         i_sdram_ready,
    input  logic         i_sdram_busy,
    output logic         o_sdram_en,
    output logic         o_sdram_we,
    output logic [23: 0] o_sdram_addr_off,
    output logic [31: 0] o_sdram_wdata,
    output logic [3: 0]  o_sdram_be_n,

    // =========================
    // VGA VRAM interface
    // =========================
    output logic         o_vga_mem_en_w,
    output logic         o_vga_mem_en_r,
    output logic [19: 0] o_vga_mem_addr,
    output logic [7: 0]  o_vga_mem_data_w,
    input  logic [7: 0]  i_vga_mem_data_r,

    // =========================
    // VGA I/O interface
    // =========================
    output logic         o_vga_io_en_w,
    output logic         o_vga_io_en_r,
    output logic [15: 0] o_vga_io_addr,
    output logic [7: 0]  o_vga_io_data_w,
    input  logic [7: 0]  i_vga_io_data_r,
    output logic         o_pci_vga_active,
    output logic [23: 0] o_pci_vga_rgb,
    output logic         o_pci_vga_hsync,
    output logic         o_pci_vga_vsync,

    // =========================
    // PS2 keyboard/mouse interface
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
    // SDIO interface
    // =========================
    output logic         o_sdio_clk,
    output logic         o_sdio_cmd_o,
    output logic         o_sdio_cmd_oe,
    input  logic         i_sdio_cmd_i,
    output logic [3: 0]  o_sdio_dat_o,
    output logic         o_sdio_dat_oe,
    input  logic [3: 0]  i_sdio_dat_i,

    // =========================
    // Interrupt output
    // =========================
    output logic         o_pic_intr,
    input  logic         i_pic_inta,

    // =========================
    // NMI / board signals (speaker, fast reset from system port A)
    // =========================
    input  logic         i_nmi_ext,
    output logic         o_nmi,
    output logic         o_speaker,
    output logic         o_fast_reset,
    output logic [7: 0]  o_pic_inta_vector,

    // =========================
    // Device interfaces
    input  logic [23: 0]  i_dev_ata_dma_bytes,
    input  logic          i_dev_ata_dma_disk_ready,
    input  logic          i_dev_ata_dma_disk_valid,
    input  logic [15: 0]  i_dev_ata_dma_disk_word,
    input  logic          i_dev_ata_dma_error,
    input  logic          i_dev_ata_dma_fault,
    input  logic          i_dev_ata_dma_memory_ready,
    input  logic          i_dev_ata_dma_memory_valid,
    input  logic [15: 0]  i_dev_ata_dma_memory_word,
    input  logic          i_dev_ata_dma_request,
    input  logic          i_dev_ata_dma_to_memory,
    output logic [15: 0]  o_dev_chip_io_addr,
    output logic          o_dev_chip_io_vld,
    output logic          o_dev_chip_io_we,
    output logic          o_dev_cs_com2_n,
    output logic          o_dev_cs_com3_n,
    output logic          o_dev_cs_com4_n,
    output logic          o_dev_cs_com_n,
    output logic          o_dev_cs_dma_n,
    output logic          o_dev_cs_ide_n,
    output logic          o_dev_cs_lpt2_n,
    output logic          o_dev_cs_lpt_n,
    output logic          o_dev_cs_pci_n,
    output logic          o_dev_cs_pic_m_n,
    output logic          o_dev_cs_pic_s_n,
    output logic          o_dev_cs_pit_n,
    output logic          o_dev_cs_ps2_n,
    output logic          o_dev_cs_rtc_n,
    output logic          o_dev_cs_sysport_n,
    input  logic [31: 0]  i_dev_dma_master_addr,
    output logic [ 7: 0]  o_dev_dma_master_rdata,
    output logic          o_dev_dma_master_ready,
    input  logic          i_dev_dma_master_valid,
    input  logic [ 7: 0]  i_dev_dma_master_wdata,
    input  logic          i_dev_dma_master_we,
    output logic [3: 0]   o_dev_i_bus_be_n,
    output logic [31: 0]  o_dev_i_bus_data_write,
    output logic          o_dev_i_pic_inta,
    output logic          o_dev_i_ps2_aux_clk_in,
    output logic          o_dev_i_ps2_aux_dat_in,
    output logic          o_dev_i_ps2_kbd_clk_in,
    output logic          o_dev_i_ps2_kbd_dat_in,
    output logic          o_dev_i_sdio_cmd_i,
    output logic [3: 0]   o_dev_i_sdio_dat_i,
    output logic [31: 0]  o_dev_i_sdram_rdata,
    input  logic          i_dev_ide_irq,
    input  logic [ 7: 0]  i_dev_inta_vector_m,
    input  logic [ 7: 0]  i_dev_inta_vector_s,
    input  logic          i_dev_intr_m,
    input  logic          i_dev_intr_s,
    output logic [ 7: 0]  o_dev_ir_m,
    output logic          o_dev_is_vga_io_access,
    output logic [ 3: 0]  o_dev_mux_be_act,
    output logic          o_dev_mux_valid,
    output logic [31: 0]  o_dev_mux_wdata,
    output logic          o_dev_mux_we,
    input  logic          i_dev_o_fast_reset,
    input  logic          i_dev_o_pci_vga_active,
    input  logic          i_dev_o_pci_vga_hsync,
    input  logic [23: 0]  i_dev_o_pci_vga_rgb,
    input  logic          i_dev_o_pci_vga_vsync,
    input  logic          i_dev_o_ps2_aux_clk_oe,
    input  logic          i_dev_o_ps2_aux_clk_out,
    input  logic          i_dev_o_ps2_aux_dat_oe,
    input  logic          i_dev_o_ps2_aux_dat_out,
    input  logic          i_dev_o_ps2_kbd_clk_oe,
    input  logic          i_dev_o_ps2_kbd_clk_out,
    input  logic          i_dev_o_ps2_kbd_dat_oe,
    input  logic          i_dev_o_ps2_kbd_dat_out,
    input  logic          i_dev_o_sdio_clk,
    input  logic          i_dev_o_sdio_cmd_o,
    input  logic          i_dev_o_sdio_cmd_oe,
    input  logic [3: 0]   i_dev_o_sdio_dat_o,
    input  logic          i_dev_o_sdio_dat_oe,
    input  logic          i_dev_o_speaker,
    input  logic [23: 0]  i_dev_pci_cfg_addr,
    input  logic [3: 0]   i_dev_pci_cfg_be,
    output logic [31: 0]  o_dev_pci_cfg_rdata,
    input  logic          i_dev_pci_cfg_valid,
    input  logic [31: 0]  i_dev_pci_cfg_wdata,
    input  logic          i_dev_pci_cfg_write,
    input  logic [31: 0]  i_dev_pci_dma_addr,
    input  logic [3: 0]   i_dev_pci_dma_be,
    output logic          o_dev_pci_dma_error,
    output logic          o_dev_pci_dma_ready,
    input  logic          i_dev_pci_dma_valid,
    input  logic [31: 0]  i_dev_pci_dma_wdata,
    input  logic          i_dev_pci_dma_write,
    output logic [15: 0]  o_dev_pci_elcr,
    output logic [15: 0]  o_dev_pci_ide_addr,
    input  logic [191: 0] i_dev_pci_ide_bars,
    output logic [3: 0]   o_dev_pci_ide_bm_be,
    output logic          o_dev_pci_ide_bm_hit,
    input  logic [31: 0]  i_dev_pci_ide_bm_rdata,
    output logic          o_dev_pci_ide_bm_select,
    output logic [31: 0]  o_dev_pci_ide_bm_wdata,
    input  logic          i_dev_pci_ide_busy,
    input  logic [2: 0]   i_dev_pci_ide_command,
    output logic          o_dev_pci_ide_native_irq,
    input  logic [31: 0]  i_dev_pci_ide_raw_cfg,
    output logic          o_dev_pci_ide_select,
    output logic          o_dev_pic_cascade_selected,
    output logic [ 7: 0]  o_dev_pic_slave_ir_merged,
    input  logic          i_dev_pit_out0,
    input  logic          i_dev_pit_out1_unused,
    input  logic          i_dev_pit_out2,
    input  logic          i_dev_ps2_aux_irq,
    input  logic          i_dev_ps2_kbd_irq,
    input  logic [ 7: 0]  i_dev_r_com,
    input  logic [ 7: 0]  i_dev_r_com2,
    input  logic [ 7: 0]  i_dev_r_com3,
    input  logic [ 7: 0]  i_dev_r_com4,
    input  logic [ 7: 0]  i_dev_r_dma,
    input  logic [15: 0]  i_dev_r_ide,
    input  logic [ 7: 0]  i_dev_r_lpt,
    input  logic [ 7: 0]  i_dev_r_lpt2,
    input  logic [31: 0]  i_dev_r_pci,
    input  logic [ 7: 0]  i_dev_r_pic_m,
    input  logic [ 7: 0]  i_dev_r_pic_s,
    input  logic [ 7: 0]  i_dev_r_pit,
    input  logic [ 7: 0]  i_dev_r_ps2,
    input  logic [ 7: 0]  i_dev_r_rtc,
    input  logic [ 7: 0]  i_dev_r_sysport,
    output logic          o_dev_rd_com2_n,
    output logic          o_dev_rd_com3_n,
    output logic          o_dev_rd_com4_n,
    output logic          o_dev_rd_com_n,
    output logic          o_dev_rd_dma_n,
    output logic          o_dev_rd_ide_n,
    output logic          o_dev_rd_lpt2_n,
    output logic          o_dev_rd_lpt_n,
    output logic          o_dev_rd_pci_n,
    output logic          o_dev_rd_pic_m_n,
    output logic          o_dev_rd_pic_s_n,
    output logic          o_dev_rd_pit_n,
    output logic          o_dev_rd_ps2_n,
    output logic          o_dev_rd_rtc_n,
    output logic          o_dev_rd_sysport_n,
    input  logic          i_dev_rtc_irq,
    input  logic          i_dev_rtc_nmi_mask,
    input  logic          i_dev_sysport_a20_en,
    input  logic [31: 0]  i_dev_vga_addr,
    input  logic [15: 0]  i_dev_vga_bank,
    input  logic [3: 0]   i_dev_vga_be,
    input  logic [31: 0]  i_dev_vga_cfg_rdata,
    output logic          o_dev_vga_cfg_select,
    input  logic [2: 0]   i_dev_vga_command,
    input  logic [15: 0]  i_dev_vga_io_rdata,
    input  logic          i_dev_vga_io_ready,
    input  logic [15: 0]  i_dev_vga_legacy_addr,
    input  logic [7: 0]   i_dev_vga_legacy_wdata,
    input  logic          i_dev_vga_legacy_write,
    input  logic [31: 0]  i_dev_vga_lfb_base,
    output logic          o_dev_vga_ready,
    input  logic [31: 0]  i_dev_vga_rom_base,
    input  logic          i_dev_vga_rom_enable,
    input  logic          i_dev_vga_valid,
    input  logic [31: 0]  i_dev_vga_wdata,
    input  logic          i_dev_vga_write,
    output logic          o_dev_wr_com2_n,
    output logic          o_dev_wr_com3_n,
    output logic          o_dev_wr_com4_n,
    output logic          o_dev_wr_com_n,
    output logic          o_dev_wr_dma_n,
    output logic          o_dev_wr_ide_n,
    output logic          o_dev_wr_lpt2_n,
    output logic          o_dev_wr_lpt_n,
    output logic          o_dev_wr_pci_n,
    output logic          o_dev_wr_pic_m_n,
    output logic          o_dev_wr_pic_s_n,
    output logic          o_dev_wr_pit_n,
    output logic          o_dev_wr_ps2_n,
    output logic          o_dev_wr_rtc_n,
    output logic          o_dev_wr_sysport_n,

    // Clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    // ============================================================
    // memory address range definitions (32-bit address space)
    // ============================================================
    localparam logic [31: 0] MEM_END_RAM         = 32'h0009_FFFF;
    localparam logic [31: 0] MEM_BASE_VRAM       = 32'h000A_0000;
    localparam logic [31: 0] MEM_END_VRAM        = 32'h000B_FFFF;
    localparam logic [31: 0] MEM_BASE_EXT_BIOS   = 32'h000C_0000;
    localparam logic [31: 0] MEM_END_EXT_BIOS    = 32'h000D_FFFF;
    // E0000鈥揊FFFF: 128KiB system BIOS (SeaBIOS)
    localparam logic [31: 0] MEM_BASE_SYS_BIOS   = 32'h000E_0000;
    localparam logic [31: 0] MEM_END_SYS_BIOS    = 32'h000F_FFFF;
    // SeaBIOS flash alias at top of 4GiB (BIOS_SRC_OFFSET path)
    localparam logic [31: 0] MEM_BASE_BIOS_HI    = 32'hFFFE_0000;
    localparam logic [31: 0] LP_MEM_BASE_EXT_RAM = 32'h0010_0000;
    localparam logic [31: 0] LP_MEM_END_EXT_RAM  = 32'h00FF_FFFF;
    localparam logic [31: 0] MEM_BASE_SDRAM      = 32'h0100_0000;
    localparam logic [31: 0] MEM_END_SDRAM       = 32'h01FF_FFFF;

    // ============================================================
    // I/O port address range definitions (16-bit address space)
    // ============================================================
    localparam logic [15: 0] IO_BASE_VGA         = 16'h03B0;
    localparam logic [15: 0] IO_END_VGA          = 16'h03DF;

    // ============================================================
    // address decode signals
    // ============================================================
    logic is_memory_access;
    logic is_io_access;
    logic is_ram_access;
    logic is_vram_access;
    logic is_ext_bios_access;
    logic is_sys_bios_access;
    logic is_sdram_access;
    logic is_vga_io_access;
    logic is_other_io_access;
    logic is_chipset_io;
    logic sysport_a20_en;
    logic [31: 0] decode_addr;
    logic decode_ram_low_hit;
    logic decode_ext_ram_hit;
    logic decode_vram_hit;
    logic decode_ext_bios_hit;
    logic decode_sys_bios_hit;
    logic decode_bios_hi_hit;
    logic decode_sdram_hit;
    logic is_main_mem_access;
    logic vram_write_access;
    logic vram_read_access;
    logic [19: 0] vram_offset;
    logic chip_sel_gate;
    logic chip_rd_gate;
    logic chip_wr_gate;
    logic [15: 0] chip_io_addr;
    logic io_pic_m_range_hit;
    logic io_pic_s_range_hit;
    logic io_com1_range_hit;
    logic io_com2_range_hit;
    logic io_com3_range_hit;
    logic io_com4_range_hit;
    logic io_lpt1_range_hit;
    logic io_lpt2_range_hit;
    logic io_vga_range_hit;
    logic io_chipset_low_hit;
    logic io_chipset_dma_hit;
    logic io_chipset_pic_hit;
    logic io_chipset_pit_hit;
    logic io_chipset_kbd_hit;
    logic io_chipset_rtc_hit;
    logic [2: 0] pci_ide_command;
    logic [191: 0] pci_ide_bars;
    logic pci_ide_native, pci_ide_busy, pci_ide_hit;
    logic pci_ide_cmd_hit, pci_ide_ctrl_hit, pci_ide_bm_hit;
    logic [15: 0] pci_ide_addr;
    logic [31: 0] pci_ide_bm_rdata, pci_ide_bm_wdata;
    logic [3: 0] pci_ide_bm_be;
    logic pci_ide_bm_select;
    logic pci_ide_legacy_irq, pci_ide_native_irq;
    logic pci_elcr_hit;
    logic [7: 0] pci_elcr_rdata;
    logic [15: 0] pci_irq_lines, pci_elcr;
    logic ata_dma_error;
    logic ata_dma_request, ata_dma_to_memory, ata_dma_disk_valid, ata_dma_disk_ready;
    logic ata_dma_memory_valid, ata_dma_memory_ready, ata_dma_fault;
    logic [23: 0] ata_dma_bytes;
    logic [15: 0] ata_dma_disk_word, ata_dma_memory_word;
    logic pci_dma_valid, pci_dma_write, pci_dma_ready, pci_dma_error;
    logic pci_dma_selected, pci_dma_in_flight, pci_dma_addr_valid;
    logic [31: 0] pci_dma_addr, pci_dma_wdata;
    logic [3: 0] pci_dma_be;
    logic ide_irq;
    logic pci_cfg_valid;
    logic pci_cfg_write;
    logic [23: 0] pci_cfg_addr;
    logic [3: 0] pci_cfg_be;
    logic [31: 0] pci_cfg_wdata;
    logic [31: 0] pci_cfg_rdata;
    logic [31: 0] pci_ide_rdata;
    logic pci_ide_select;
    logic io_chipset_ide_hit;
    logic io_chipset_lpt_hit;
    logic io_chipset_uart_hit;
    logic io_chipset_sysport_hit;
    logic io_chipset_dbgcon_hit;
    logic io_chipset_pci_hit;
    logic io_chipset_system_hit;
    logic io_chipset_periph_hit;
    logic io_chipset_serial_hit;
    logic chipset_hit_system;
    logic chipset_hit_serial;
    logic chipset_hit_storage;
    logic chipset_hit_any;
    logic hit_ide_range;
    logic hit_ide_ctrl;

    logic         dma_master_valid;
    logic         dma_master_we;
    logic         dma_selected;
    logic         dma_in_flight;
    logic [31: 0] dma_master_addr;
    logic [ 7: 0] dma_master_wdata;
    logic [ 7: 0] dma_master_rdata;
    logic         dma_master_ready;
    logic         mux_valid;
    logic         mux_we;
    logic         mux_io;
    logic [31: 0] mux_addr;
    logic [31: 0] mux_wdata;

    logic vga_selected, vga_in_flight, vga_valid, vga_write, vga_ready;
    logic [31: 0] vga_addr, vga_wdata, vga_cfg_rdata, vga_lfb_base;
    logic [3: 0] vga_be;
    logic [15: 0] vga_bank, vga_io_rdata;
    logic [2: 0] vga_command;
    logic [31: 0] vga_rom_base;
    logic vga_rom_enable, vga_rom_hit;
    logic vga_legacy_write;
    logic [15: 0] vga_legacy_addr;
    logic [7: 0] vga_legacy_wdata;
    logic vga_cfg_select, vga_io_ready, vga_dispi_hit, vga_lfb_hit, vga_bank_hit;
    logic [23: 0] vga_cpu_offset;
    localparam logic [23: 0] LP_VRAM_BASE = 24'hC0_0000;

    // Retain ownership of an SDRAM request until its completion; never steal a CPU response.
    assign dma_selected = dma_in_flight ||
                          (dma_master_valid && !vga_in_flight && !pci_dma_in_flight && !i_sdram_busy && !i_sdram_ready);
    assign pci_dma_selected = pci_dma_in_flight ||
                              (pci_dma_valid && !vga_in_flight && !dma_selected && !i_sdram_busy && !i_sdram_ready);
    assign vga_selected = vga_in_flight || (vga_valid && !dma_selected && !pci_dma_selected &&
                           !i_sdram_busy && !i_sdram_ready);
    assign vga_ready = vga_selected && i_sdram_ready;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) vga_in_flight <= 1'b0;
        else if (vga_selected) vga_in_flight <= !i_sdram_ready;
    end
    assign mux_valid    = i_bus_valid && !dma_selected && !pci_dma_selected;
    assign mux_we       = i_bus_write_enable;
    assign mux_io       = i_bus_io_access;
    assign mux_addr     = i_bus_address;
    assign mux_wdata    = i_bus_data_write;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dma_in_flight <= 1'b0;
        else if (dma_selected)
            dma_in_flight <= !i_sdram_ready;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pci_dma_in_flight <= 1'b0;
        else if (pci_dma_selected)
            pci_dma_in_flight <= pci_dma_valid && pci_dma_addr_valid && !i_sdram_ready;
    end

    // ============================================================
    // address decode logic
    // ============================================================
    // Distinguish memory access from I/O access
    // In x86 architecture, I/O access uses IN/OUT instructions with dedicated I/O address space
    // CPU distinguishes via i_bus_io_access signal:
    // - i_bus_io_access = 0: memory access
    // - i_bus_io_access = 1: I/O port access (lower 16 bits are I/O port address)

assign is_memory_access   = !mux_io;

// A20 gate (system port 0x92 bit 1): when disabled, masks physical bit 20,
// real-mode 1 MiB wraparound matches a real PC with A20 disabled.
assign decode_addr         = sysport_a20_en ? mux_addr : (mux_addr & 32'hFFEF_FFFF);
assign decode_ram_low_hit  = (decode_addr <= MEM_END_RAM);
assign decode_ext_ram_hit  = (decode_addr >= LP_MEM_BASE_EXT_RAM) &&
                             (decode_addr <= (P_ENABLE_PCI_VGA ? 32'h00BF_FFFF : LP_MEM_END_EXT_RAM));
assign decode_vram_hit     = (decode_addr >= MEM_BASE_VRAM) &&
                             (decode_addr <= MEM_END_VRAM);
assign decode_ext_bios_hit = (decode_addr >= MEM_BASE_EXT_BIOS) &&
                             (decode_addr <= MEM_END_EXT_BIOS);
assign decode_sys_bios_hit = (decode_addr >= MEM_BASE_SYS_BIOS) &&
                             (decode_addr <= MEM_END_SYS_BIOS);
assign decode_bios_hi_hit  = (decode_addr >= MEM_BASE_BIOS_HI);
assign decode_sdram_hit    = (decode_addr >= MEM_BASE_SDRAM) &&
                             (decode_addr <= (P_ENABLE_PCI_VGA ? 32'h01BF_FFFF : MEM_END_SDRAM));
assign is_ram_access      = is_memory_access && (decode_ram_low_hit | decode_ext_ram_hit);
assign is_vram_access     = is_memory_access && decode_vram_hit && !vga_bank_hit &&
                           (!P_ENABLE_PCI_VGA || vga_command[1]);
assign vga_rom_hit = P_ENABLE_PCI_VGA && vga_rom_enable && vga_command[1] &&
                     vga_rom_base != 0 && decode_addr[31:16] == vga_rom_base[31:16];
assign is_ext_bios_access = is_memory_access && (decode_ext_bios_hit || vga_rom_hit);
assign is_sys_bios_access = is_memory_access && (decode_sys_bios_hit | decode_bios_hi_hit);
assign is_sdram_access    = is_memory_access && (decode_sdram_hit || vga_lfb_hit || vga_bank_hit);
assign vga_lfb_hit = P_ENABLE_PCI_VGA && vga_command[1] && vga_lfb_base != 0 &&
                     decode_addr[31:22] == vga_lfb_base[31:22];
assign vga_bank_hit = P_ENABLE_PCI_VGA && o_pci_vga_active && vga_command[1] &&
                      decode_addr[31:16] == 16'h000A;
assign vga_cpu_offset = vga_bank_hit ? LP_VRAM_BASE + {2'b00, vga_bank[5:0], decode_addr[15:0]} :
                        LP_VRAM_BASE + {2'b00, decode_addr[21:0]};

assign is_io_access       = mux_io;
assign chip_io_addr       = mux_addr[15: 0];
assign io_vga_range_hit   = (chip_io_addr >= IO_BASE_VGA) &&
                            (chip_io_addr <= IO_END_VGA);
assign vga_dispi_hit = P_ENABLE_PCI_VGA && (chip_io_addr == 16'h01CE || chip_io_addr == 16'h01CF);
assign is_vga_io_access   = is_io_access && (io_vga_range_hit || vga_dispi_hit) &&
                           (!P_ENABLE_PCI_VGA || vga_command[0]);
assign is_other_io_access = is_io_access && !is_vga_io_access;

assign io_chipset_low_hit     = (chip_io_addr <= 16'h000F);
assign io_chipset_dma_hit     = ((chip_io_addr >= 16'h0080) && (chip_io_addr <= 16'h008F)) ||
                                ((chip_io_addr >= 16'h00C0) && (chip_io_addr <= 16'h00DF));
assign io_pic_m_range_hit     = (chip_io_addr >= 16'h0020) &&
                                (chip_io_addr <= 16'h0021);
assign io_pic_s_range_hit     = (chip_io_addr >= 16'h00A0) &&
                                (chip_io_addr <= 16'h00A1);
assign io_chipset_pic_hit     = io_pic_m_range_hit | io_pic_s_range_hit;
assign io_chipset_pit_hit     = (chip_io_addr >= 16'h0040) &&
                                (chip_io_addr <= 16'h0043);
assign io_chipset_kbd_hit     = (chip_io_addr == 16'h0060) ||
                                (chip_io_addr == 16'h0064);
assign io_chipset_rtc_hit     = (chip_io_addr >= 16'h0070) &&
                                (chip_io_addr <= 16'h0071);
assign hit_ide_range          = (chip_io_addr >= 16'h01F0) &&
                                (chip_io_addr <= 16'h01F7);
assign hit_ide_ctrl           = (chip_io_addr == 16'h03F6);
assign io_chipset_ide_hit     = pci_ide_hit;
assign io_lpt1_range_hit      = (chip_io_addr >= 16'h0378) &&
                                (chip_io_addr <= 16'h037F);
assign io_lpt2_range_hit      = (chip_io_addr >= 16'h0278) &&
                                (chip_io_addr <= 16'h027F);
assign io_chipset_lpt_hit     = io_lpt1_range_hit | io_lpt2_range_hit;
assign io_com1_range_hit      = (chip_io_addr >= 16'h03F8) &&
                                (chip_io_addr <= 16'h03FF);
assign io_com2_range_hit      = (chip_io_addr >= 16'h02F8) &&
                                (chip_io_addr <= 16'h02FF);
assign io_com3_range_hit      = (chip_io_addr >= 16'h03E8) &&
                                (chip_io_addr <= 16'h03EF);
assign io_com4_range_hit      = (chip_io_addr >= 16'h02E8) &&
                                (chip_io_addr <= 16'h02EF);
assign io_chipset_uart_hit    = io_com1_range_hit | io_com2_range_hit |
                                io_com3_range_hit | io_com4_range_hit;
assign io_chipset_sysport_hit = (chip_io_addr == 16'h0061) ||
                                (chip_io_addr == 16'h0092);
assign io_chipset_dbgcon_hit  = (chip_io_addr == 16'h0402);
assign io_chipset_pci_hit     = (chip_io_addr >= 16'h0CF8) &&
                                (chip_io_addr <= 16'h0CFF);
assign pci_elcr_hit = chip_io_addr == 16'h04D0 || chip_io_addr == 16'h04D1;
assign io_chipset_system_hit = pci_elcr_hit | io_chipset_low_hit | io_chipset_dma_hit |
                               io_chipset_pic_hit | io_chipset_pit_hit |
                               io_chipset_kbd_hit | io_chipset_rtc_hit |
                               io_chipset_sysport_hit | io_chipset_dbgcon_hit;
assign io_chipset_periph_hit = io_chipset_ide_hit | io_chipset_lpt_hit |
                               io_chipset_pci_hit;
assign io_chipset_serial_hit = io_chipset_uart_hit;
assign is_chipset_io = is_other_io_access &
                       (io_chipset_system_hit | io_chipset_periph_hit | io_chipset_serial_hit);
    logic [ 7: 0] chipset_io_rdata;
    logic         chipset_io_hit;

    // ============================================================
    // data selection signals
    // ============================================================
    logic [31: 0] bios_data_selected;
    logic [31: 0] ext_bios_data_selected;
    logic [31: 0] io_data_selected;

// Ready signal
logic vram_ready_internal;
logic bios_ready_internal;
logic ext_bios_ready_internal;
logic sdram_ready_internal;
logic io_ready_internal;
logic vram_rd_pend_r;
logic vram_rd_ready_r;
logic         vram_wr_busy_r;
logic [ 2: 0] vram_wr_count_r;
logic [19: 0] vram_wr_addr_r;
logic [31: 0] vram_wr_wdata_r;
logic [ 2: 0] vram_be_count;
logic [ 7: 0] vram_wr_lane_data;
logic [ 3: 0] mux_be_act;
logic [ 7: 0] io_byte_data;

assign mux_be_act = ~i_bus_be_n;
assign is_main_mem_access = is_ram_access | is_sdram_access;
assign vram_write_access  = is_vram_access & mux_valid & mux_we;
assign vram_read_access   = is_vram_access & mux_valid & ~mux_we;
assign vram_offset        = decode_addr[19: 0] - MEM_BASE_VRAM[19: 0];
assign vram_be_count = {2'b0, mux_be_act[0]} + {2'b0, mux_be_act[1]} +
                       {2'b0, mux_be_act[2]} + {2'b0, mux_be_act[3]};

assign bios_data_selected = is_sys_bios_access ? i_bios_rdata : 32'h0;
assign ext_bios_data_selected = is_ext_bios_access ? i_ext_bios_rdata : 32'h0;
assign vram_ready_internal = vram_wr_busy_r ? (vram_wr_count_r == 3'd1) :
                             ((vram_write_access) ? (vram_be_count <= 3'd1) :
                                                    vram_rd_ready_r);
assign bios_ready_internal = is_sys_bios_access ? i_bios_ready : 1'b0;
assign ext_bios_ready_internal = is_ext_bios_access ? i_ext_bios_ready : 1'b0;
assign sdram_ready_internal = (is_main_mem_access) ? i_sdram_ready : 1'b0;
assign io_ready_internal = is_vga_io_access ? (P_ENABLE_PCI_VGA ? vga_io_ready :
                           (o_vga_io_en_w | o_vga_io_en_r)) : is_other_io_access;

logic         chip_io_vld;
logic         chip_io_we;

assign chip_io_vld  = mux_valid && mux_io && is_chipset_io;
assign chip_io_we   = mux_we;

logic [ 7: 0] r_dma, r_pic_m, r_pic_s, r_pit, r_ps2, r_sysport, r_rtc, r_com, r_com2, r_com3, r_com4, r_lpt, r_lpt2;
logic [15: 0] r_ide;
logic [31: 0] r_pci;

logic hit_dma;
logic hit_pic_m;
logic hit_pic_s;
logic hit_pit;
logic hit_ps2;
logic hit_sysport;
logic hit_rtc;
logic hit_com;
logic hit_com2;
logic hit_com3;
logic hit_com4;
logic hit_lpt;
logic hit_lpt2;
logic hit_ide;
logic hit_pci;

assign chipset_hit_system  = pci_elcr_hit | hit_dma | hit_pic_m | hit_pic_s | hit_pit |
                             hit_ps2 | hit_sysport | hit_rtc;
assign chipset_hit_serial  = hit_com | hit_com2 | hit_com3 | hit_com4 |
                             hit_lpt | hit_lpt2;
assign chipset_hit_storage = hit_ide | hit_pci;
assign chipset_hit_any     = chipset_hit_system | chipset_hit_serial | chipset_hit_storage;
assign chipset_io_hit      = chip_sel_gate & chipset_hit_any;

logic cs_dma_n;
logic rd_dma_n;
logic wr_dma_n;

logic cs_pic_m_n;
logic rd_pic_m_n;
logic wr_pic_m_n;

logic cs_pic_s_n;
logic rd_pic_s_n;
logic wr_pic_s_n;

logic cs_pit_n;
logic rd_pit_n;
logic wr_pit_n;

logic cs_ps2_n;
logic rd_ps2_n;
logic wr_ps2_n;

logic cs_sysport_n;
logic rd_sysport_n;
logic wr_sysport_n;

logic cs_rtc_n;
logic rd_rtc_n;
logic wr_rtc_n;

logic cs_com_n;
logic rd_com_n;
logic wr_com_n;

logic cs_com2_n;
logic rd_com2_n;
logic wr_com2_n;

logic cs_com3_n;
logic rd_com3_n;
logic wr_com3_n;

logic cs_com4_n;
logic rd_com4_n;
logic wr_com4_n;

logic cs_lpt_n;
logic rd_lpt_n;
logic wr_lpt_n;

logic cs_lpt2_n;
logic rd_lpt2_n;
logic wr_lpt2_n;

logic cs_ide_n;
logic rd_ide_n;
logic wr_ide_n;

logic cs_pci_n;
logic rd_pci_n;
logic wr_pci_n;

assign hit_dma = io_chipset_low_hit | io_chipset_dma_hit;
assign hit_pic_m = io_pic_m_range_hit;
assign hit_pic_s = io_pic_s_range_hit;
assign hit_pit = io_chipset_pit_hit;
assign hit_ps2 = io_chipset_kbd_hit;
assign hit_sysport = io_chipset_sysport_hit;
assign hit_rtc = io_chipset_rtc_hit;
assign hit_com = io_com1_range_hit;
assign hit_com2 = io_com2_range_hit;
assign hit_com3 = io_com3_range_hit;
assign hit_com4 = io_com4_range_hit;
assign hit_lpt = io_lpt1_range_hit;
assign hit_lpt2 = io_lpt2_range_hit;
assign hit_ide = io_chipset_ide_hit;
assign hit_pci = io_chipset_pci_hit;

assign chip_sel_gate = chip_io_vld;
assign chip_rd_gate  = chip_io_vld & ~chip_io_we;
assign chip_wr_gate  = chip_io_vld &  chip_io_we;

assign cs_dma_n = !(chip_sel_gate & hit_dma);
assign rd_dma_n = !(chip_rd_gate & hit_dma);
assign wr_dma_n = !(chip_wr_gate & hit_dma);
assign cs_pic_m_n = !(chip_sel_gate & hit_pic_m);
assign rd_pic_m_n = !(chip_rd_gate & hit_pic_m);
assign wr_pic_m_n = !(chip_wr_gate & hit_pic_m);
assign cs_pic_s_n = !(chip_sel_gate & hit_pic_s);
assign rd_pic_s_n = !(chip_rd_gate & hit_pic_s);
assign wr_pic_s_n = !(chip_wr_gate & hit_pic_s);
assign cs_pit_n = !(chip_sel_gate & hit_pit);
assign rd_pit_n = !(chip_rd_gate & hit_pit);
assign wr_pit_n = !(chip_wr_gate & hit_pit);
assign cs_ps2_n = !(chip_sel_gate & hit_ps2);
assign rd_ps2_n = !(chip_rd_gate & hit_ps2);
assign wr_ps2_n = !(chip_wr_gate & hit_ps2);
assign cs_sysport_n = !(chip_sel_gate & hit_sysport);
assign rd_sysport_n = !(chip_rd_gate & hit_sysport);
assign wr_sysport_n = !(chip_wr_gate & hit_sysport);
assign cs_rtc_n = !(chip_sel_gate & hit_rtc);
assign rd_rtc_n = !(chip_rd_gate & hit_rtc);
assign wr_rtc_n = !(chip_wr_gate & hit_rtc);
assign cs_com_n = !(chip_sel_gate & hit_com);
assign rd_com_n = !(chip_rd_gate & hit_com);
assign wr_com_n = !(chip_wr_gate & hit_com);
assign cs_com2_n = !(chip_sel_gate & hit_com2);
assign rd_com2_n = !(chip_rd_gate & hit_com2);
assign wr_com2_n = !(chip_wr_gate & hit_com2);
assign cs_com3_n = !(chip_sel_gate & hit_com3);
assign rd_com3_n = !(chip_rd_gate & hit_com3);
assign wr_com3_n = !(chip_wr_gate & hit_com3);
assign cs_com4_n = !(chip_sel_gate & hit_com4);
assign rd_com4_n = !(chip_rd_gate & hit_com4);
assign wr_com4_n = !(chip_wr_gate & hit_com4);
assign cs_lpt_n = !(chip_sel_gate & hit_lpt);
assign rd_lpt_n = !(chip_rd_gate & hit_lpt);
assign wr_lpt_n = !(chip_wr_gate & hit_lpt);
assign cs_lpt2_n = !(chip_sel_gate & hit_lpt2);
assign rd_lpt2_n = !(chip_rd_gate & hit_lpt2);
assign wr_lpt2_n = !(chip_wr_gate & hit_lpt2);
assign cs_ide_n = !(chip_sel_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);
assign rd_ide_n = !(chip_rd_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);
assign wr_ide_n = !(chip_wr_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);
assign cs_pci_n = !(chip_sel_gate & hit_pci);
assign rd_pci_n = !(chip_rd_gate & hit_pci);
assign wr_pci_n = !(chip_wr_gate & hit_pci);

// ISA debug console (port 0x402): sink for SeaBIOS/QEMU debugcon output.
// Writes complete immediately (io_ready_internal covers all non-VGA I/O), and data is latched for simulation observation;
// each transaction generates a single pulse (edge-qualified by hit_r to deduplicate multi-cycle valid).
logic         dbgcon_write_pulse_r;
logic [ 7: 0] dbgcon_write_data_r;
logic         dbgcon_hit_r;

// Functional block: Detect a fresh debug-control port write and latch the captured data byte.
always_ff @(posedge clk or negedge rst_n) begin : ff_debugcon
    if (~rst_n) begin
        dbgcon_write_pulse_r <= 1'b0;
        dbgcon_write_data_r  <= 8'h00;
        dbgcon_hit_r         <= 1'b0;
    end else begin
        dbgcon_write_pulse_r <= 1'b0;
        dbgcon_hit_r         <= chip_wr_gate & io_chipset_dbgcon_hit;
        if (chip_wr_gate & io_chipset_dbgcon_hit & ~dbgcon_hit_r)
            dbgcon_write_data_r <= i_bus_data_write[ 7: 0];
    end
end

logic pit_out0;   // PIT channel 0 OUT to IRQ0
logic pit_out2;   // PIT channel 2 OUT to PC speaker (system port 0x61)
logic       intr_m, intr_s;  // master/slave PIC INTR
logic [ 7: 0] inta_vector_m;
logic [ 7: 0] inta_vector_s;

logic [ 7: 0] ir_m;            // master PIC IRR input vector
logic       rtc_irq;           // aggregated RTC alarm/periodic interrupt sources
// INTA vector: slave IRQ (cascaded on IR2) takes the slave vector; all others take the master vector
logic pic_cascade_selected;
assign pic_cascade_selected = intr_m && (inta_vector_m[2:0] == 3'd2);
assign o_pic_inta_vector = pic_cascade_selected ? inta_vector_s : inta_vector_m;
logic       rtc_nmi_mask;      // 0x70 bit 7 (0 = NMI enabled)
logic       ps2_kbd_irq;       // 8042 keyboard output buffer full
logic       ps2_aux_irq;       // 8042 AUX OBF
logic [ 7: 0] pic_slave_ir_merged; // slave IR lines merged onto master IR2

assign pic_slave_ir_merged = {1'b0, pci_ide_legacy_irq, 1'b0, ps2_aux_irq, 1'b0, 2'b0, rtc_irq} | pci_irq_lines[15: 8];

assign ir_m[0]    = pit_out0;
assign ir_m[1]    = ps2_kbd_irq;
assign ir_m[2]    = intr_s;
assign ir_m[ 7: 3] = pci_irq_lines[7: 3];



pci_irq_router u_pci_irq_router (
    .i_valid (chip_io_vld && pci_elcr_hit),
    .i_write (chip_io_we),
    .i_addr  (chip_io_addr[0]),
    .i_wdata (mux_wdata[7: 0]),
    .o_rdata (pci_elcr_rdata),
    .i_intx  ({3'b000, pci_ide_native_irq}),
    .o_irq   (pci_irq_lines),
    .o_elcr  (pci_elcr),
    .clk     (clk),
    .rst_n   (rst_n)
);





logic pit_out1_unused;

























// Compatibility-mode primary IDE function. The development identity is provisional.
pci_config_router #(
    .P_FUNCTION_COUNT (2),
    .P_BDFS           (32'h0010_0018)
) u_pci_config_router (
    .i_valid          (pci_cfg_valid),
    .i_addr           (pci_cfg_addr),
    .i_function_rdata ({vga_cfg_rdata, pci_ide_rdata}),
    .o_select         ({vga_cfg_select, pci_ide_select}),
    .o_rdata          (pci_cfg_rdata)
);




    assign pci_ide_cmd_hit = pci_ide_native ?
                             (pci_ide_bars[31: 0] != 0 && chip_io_addr[15: 3] == pci_ide_bars[15: 3]) :
                             hit_ide_range;
    assign pci_ide_ctrl_hit = pci_ide_native ?
                              (pci_ide_bars[63: 32] != 0 && 32'(chip_io_addr) == pci_ide_bars[63: 32] + 32'd2) :
                              hit_ide_ctrl;
    assign pci_ide_bm_hit = pci_ide_command[0] && pci_ide_bars[159: 128] != 0 &&
                            chip_io_addr[15: 4] == pci_ide_bars[143: 132];
    assign pci_ide_hit = (pci_ide_command[0] && (pci_ide_cmd_hit || pci_ide_ctrl_hit)) || pci_ide_bm_hit;
    assign pci_ide_addr = pci_ide_ctrl_hit ? 16'h03F6 :
                          pci_ide_native ? {13'h03E, chip_io_addr[2: 0]} : chip_io_addr;
    assign pci_ide_legacy_irq = !pci_ide_native && ide_irq;
    assign pci_ide_native_irq = pci_ide_native && ide_irq;
    assign pci_ide_bm_select = chip_io_addr[2];
    assign pci_ide_bm_be = mux_be_act << chip_io_addr[1: 0];
    assign pci_ide_bm_wdata = mux_wdata << {chip_io_addr[1: 0], 3'b000};

    logic [31: 0] pci_ide_raw_cfg;
    logic [31: 0] pci_ide_io_rdata;
    assign pci_ide_rdata = pci_ide_select && pci_cfg_addr[7: 2] == 6'h02 ?
                           {16'h0101, 7'b1000001, pci_ide_native, 8'h00} : pci_ide_raw_cfg;
    assign pci_ide_io_rdata = pci_ide_bm_hit ?
                             (chip_io_addr[3] ? 32'hFFFF_FFFF :
                              pci_ide_bm_rdata >> {chip_io_addr[1: 0], 3'b000}) :
                             {16'h0000, r_ide};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pci_ide_native <= 1'b0;
        else if (pci_ide_select && pci_cfg_write && pci_cfg_addr[7: 2] == 6'h02 &&
                 pci_cfg_be[1] && !pci_ide_busy)
            pci_ide_native <= pci_cfg_wdata[8];
    end





// Priority MUX for read data from chipset slave devices (DMA through IDE to PCI).
always_comb begin
    chipset_io_rdata = 8'hFF;
    if (chip_io_vld) begin
        if (pci_elcr_hit)
            chipset_io_rdata = pci_elcr_rdata;
        else if (hit_dma)
            chipset_io_rdata = r_dma;
        else if (hit_pic_m)
            chipset_io_rdata = r_pic_m;
        else if (hit_pic_s)
            chipset_io_rdata = r_pic_s;
        else if (hit_pit)
            chipset_io_rdata = r_pit;
        else if (hit_ps2)
            chipset_io_rdata = r_ps2;
        else if (hit_sysport)
            chipset_io_rdata = r_sysport;
        else if (hit_rtc)
            chipset_io_rdata = r_rtc;
        else if (hit_com)
            chipset_io_rdata = r_com;
        else if (hit_com2)
            chipset_io_rdata = r_com2;
        else if (hit_com3)
            chipset_io_rdata = r_com3;
        else if (hit_com4)
            chipset_io_rdata = r_com4;
        else if (hit_lpt)
            chipset_io_rdata = r_lpt;
        else if (hit_lpt2)
            chipset_io_rdata = r_lpt2;
        else if (hit_ide)
            chipset_io_rdata = pci_ide_io_rdata[7: 0];
        else if (hit_pci)
            chipset_io_rdata = r_pci[ 7: 0];
    end
end

assign o_pic_intr = intr_m;
// NMI: external sources (optionally SERR/PERR at the top level) are gated by 0x70 bit 7 before reaching the CPU
assign o_nmi = i_nmi_ext & ~rtc_nmi_mask;

// Note: VGA VRAM reads have one-cycle latency; writes may split by byte enable into two beats (stosw to B8000)

// ============================================================================
// Address translation from physical address to peripheral-internal address
// ============================================================================

// ============================================================================
// Peripheral enable signal generation
// ============================================================================

// VRAM access control: one-cycle read latency; byte-wise write splitting by byte enable (FreeDOS stosw to B8000)
always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
        vram_rd_pend_r  <= 1'b0;
        vram_rd_ready_r <= 1'b0;
        vram_wr_busy_r  <= 1'b0;
        vram_wr_count_r <= 3'd0;
        vram_wr_addr_r  <= 20'h0;
        vram_wr_wdata_r <= 32'h0;
    end else begin
        vram_rd_ready_r <= 1'b0;
        if (vram_wr_busy_r) begin
            if (vram_wr_count_r == 3'd1) begin
                vram_wr_busy_r  <= 1'b0;
                vram_wr_count_r <= 3'd0;
            end else begin
                vram_wr_count_r <= vram_wr_count_r - 3'd1;
                vram_wr_addr_r  <= vram_wr_addr_r + 20'd1;
            end
        end else if (vram_write_access && (vram_be_count > 3'd1)) begin
            vram_wr_busy_r  <= 1'b1;
            vram_wr_count_r <= vram_be_count - 3'd1;
            vram_wr_addr_r  <= vram_offset + 20'd1;
            vram_wr_wdata_r <= mux_wdata;
        end
        if (vram_read_access) begin
            if (~vram_rd_pend_r) begin
                vram_rd_pend_r <= 1'b1;
            end else begin
                vram_rd_pend_r  <= 1'b0;
                vram_rd_ready_r <= 1'b1;
            end
        end else begin
            vram_rd_pend_r <= 1'b0;
        end
    end
end

assign vram_wr_lane_data = (vram_wr_addr_r[ 1: 0] == 2'b01) ? vram_wr_wdata_r[15: 8] :
                           (vram_wr_addr_r[ 1: 0] == 2'b10) ? vram_wr_wdata_r[23: 16] :
                           (vram_wr_addr_r[ 1: 0] == 2'b11) ? vram_wr_wdata_r[31: 24] :
                                                              vram_wr_wdata_r[ 7: 0];
assign o_vga_mem_en_w = vram_wr_busy_r ||
                        (vram_write_access);
assign o_vga_mem_en_r = vram_read_access;
assign o_vga_mem_addr = vram_wr_busy_r ? vram_wr_addr_r :
                        vram_offset;
assign o_vga_mem_data_w = vram_wr_busy_r ? vram_wr_lane_data :
                          (decode_addr[ 1: 0] == 2'b01) ? mux_wdata[15: 8] :
                          (decode_addr[ 1: 0] == 2'b10) ? mux_wdata[23: 16] :
                          (decode_addr[ 1: 0] == 2'b11) ? mux_wdata[31: 24] :
                          mux_wdata[ 7: 0];

// BIOS window: low E0000-FFFFF and high FFFE0000-FFFFFFFF share the same 128 KiB image
assign o_bios_addr     = {decode_addr[16: 2], 2'b00};
assign o_ext_bios_addr = vga_rom_hit ? {1'b0, decode_addr[15:2], 2'b00} :
                         {decode_addr[16: 2], 2'b00};
assign o_bios_req      = is_sys_bios_access && mux_valid && !mux_we;
assign o_ext_bios_rom  = vga_rom_hit;
assign o_ext_bios_req  = is_ext_bios_access && mux_valid && !mux_we;
assign o_ext_bios_we   = is_ext_bios_access && !vga_rom_hit && mux_valid && mux_we && rst_n;
assign o_ext_bios_wdata = mux_wdata;
assign o_ext_bios_wstrb = mux_be_act;
assign o_bios_we       = is_sys_bios_access && mux_valid && mux_we && rst_n;
assign o_bios_wdata    = mux_wdata;
assign o_bios_wstrb    = mux_be_act;

// SDRAM (32-bit word accesses; conventional RAM and the high window map to the same physical address space, see soc_top)
// PCI bus masters may address system RAM only.
assign pci_dma_addr_valid = (pci_dma_addr < 32'h000A_0000) ||
                            (pci_dma_addr >= 32'h0010_0000 && pci_dma_addr < (P_ENABLE_PCI_VGA ? 32'h00C0_0000 : 32'h0200_0000));
assign pci_dma_ready = pci_dma_selected && (!pci_dma_addr_valid || i_sdram_ready);
assign pci_dma_error = pci_dma_selected && !pci_dma_addr_valid;
assign o_sdram_en = dma_selected ? dma_master_valid :
                    pci_dma_selected ? (pci_dma_valid && pci_dma_addr_valid) :
                    vga_selected ? vga_valid : (is_main_mem_access && mux_valid);
assign o_sdram_we = dma_selected ? dma_master_we : pci_dma_selected ? pci_dma_write : vga_selected ? vga_write : mux_we;
assign o_sdram_addr_off = dma_selected ? dma_master_addr[23:0] :
                          pci_dma_selected ? pci_dma_addr[23:0] :
                          vga_selected ? LP_VRAM_BASE + {2'b00, vga_addr[21:0]} :
                          (vga_lfb_hit || vga_bank_hit) ? vga_cpu_offset :
                          is_ram_access ? decode_addr[23:0] :
                          (decode_addr[23:0] - MEM_BASE_SDRAM[23:0]);
assign o_sdram_wdata = dma_selected ? ({24'h0, dma_master_wdata} << (8 * dma_master_addr[1:0])) :
                       pci_dma_selected ? pci_dma_wdata : vga_selected ? vga_wdata : mux_wdata;
assign o_sdram_be_n = dma_selected ? ~(4'b0001 << dma_master_addr[1:0]) :
                      pci_dma_selected ? ~pci_dma_be : vga_selected ? ~vga_be : i_bus_be_n;

// VGA I/O port access control
assign o_vga_io_en_w   = P_ENABLE_PCI_VGA ? vga_legacy_write :
                         (is_vga_io_access && mux_valid && mux_we);
assign o_vga_io_en_r   = is_vga_io_access && !vga_dispi_hit && mux_valid && !mux_we &&
                         (!P_ENABLE_PCI_VGA || vga_io_ready);
assign o_vga_io_addr   = P_ENABLE_PCI_VGA && vga_legacy_write ? vga_legacy_addr : mux_addr[15: 0];
assign o_vga_io_data_w = P_ENABLE_PCI_VGA && vga_legacy_write ? vga_legacy_wdata : mux_wdata[7:0];

// ============================================================================
// Read data path selection
// ============================================================================

// VRAM data (8-bit extended to 32 bits; read path from VGA dual-port RAM)

// BIOS data

// I/O data: a hit device returns its byte; unimplemented ports return 0xFF for 16/32-bit IN (prevents PCI from misreading 0x00FF as a present device)
assign io_byte_data = is_vga_io_access ? i_vga_io_data_r :
                      (chipset_io_hit ? chipset_io_rdata : 8'hFF);
// PCI host bridge already aligns the selected configuration byte or word to lane zero.
assign io_data_selected = is_io_access ?
                          (hit_pci && chip_io_vld ? r_pci :
                           (hit_ide && chip_io_vld ? pci_ide_io_rdata :
                            (P_ENABLE_PCI_VGA && is_vga_io_access && (vga_dispi_hit || o_pci_vga_active ||
                             (chip_io_addr != 16'h03DA && chip_io_addr != 16'h03D8 && chip_io_addr != 16'h03D9)) ?
                             {16'h0000, vga_io_rdata} :
                            (is_vga_io_access || chipset_io_hit) ? {24'h0, io_byte_data} : 32'hFFFF_FFFF))) :
                          32'h0;

// CPU read data bus: selects among SDRAM, BIOS, VGA I/O, chipset, and other sources by access type.
always_comb begin
    if (is_main_mem_access) begin
        o_bus_data_read = i_sdram_ready ? i_sdram_rdata : 32'h0;
    end else if (is_vram_access) begin
        o_bus_data_read = {24'h0, i_vga_mem_data_r};
    end else if (is_ext_bios_access) begin
        o_bus_data_read = ext_bios_data_selected;
    end else if (is_sys_bios_access) begin
        o_bus_data_read = bios_data_selected;
    end else if (is_io_access) begin
        o_bus_data_read = io_data_selected;
    end else begin
        // Unmapped addresses return 0xFFFFFFFF
        o_bus_data_read = 32'hFFFF_FFFF;
    end
end

// ============================================================================
// Ready signal generation
// ============================================================================

// Ready signals of each peripheral

// Bus ready: SDRAM and external BIOS may take multiple cycles, while other I/O completes combinationally.
logic bus_ready_internal;

// Functional block: Select the ready signal from the addressed slave region (main memory, VRAM, BIOS, or I/O).
always_comb begin
    if (is_main_mem_access) begin
        bus_ready_internal = sdram_ready_internal;
    end else if (is_vram_access) begin
        bus_ready_internal = vram_ready_internal;
    end else if (is_ext_bios_access) begin
        bus_ready_internal = ext_bios_ready_internal;
    end else if (is_sys_bios_access) begin
        bus_ready_internal = bios_ready_internal;
    end else if (is_io_access) begin
        bus_ready_internal = io_ready_internal;
    end else begin
        bus_ready_internal = mux_valid;
    end
end

assign dma_master_ready = dma_selected && i_sdram_ready;
assign dma_master_rdata = i_sdram_rdata[8 * dma_master_addr[1:0] +: 8];
assign o_bus_ready      = !dma_selected && !pci_dma_selected && (!vga_selected || !is_main_mem_access) && bus_ready_internal;

// SDRAM busy: asserted by the controller during multi-cycle transactions
assign o_bus_busy = dma_selected | pci_dma_selected |
                    ((is_main_mem_access) && (i_sdram_busy || vga_selected));

    // Connect external device responses and controls.
    assign ata_dma_bytes = i_dev_ata_dma_bytes;
    assign ata_dma_disk_ready = i_dev_ata_dma_disk_ready;
    assign ata_dma_disk_valid = i_dev_ata_dma_disk_valid;
    assign ata_dma_disk_word = i_dev_ata_dma_disk_word;
    assign ata_dma_error = i_dev_ata_dma_error;
    assign ata_dma_fault = i_dev_ata_dma_fault;
    assign ata_dma_memory_ready = i_dev_ata_dma_memory_ready;
    assign ata_dma_memory_valid = i_dev_ata_dma_memory_valid;
    assign ata_dma_memory_word = i_dev_ata_dma_memory_word;
    assign ata_dma_request = i_dev_ata_dma_request;
    assign ata_dma_to_memory = i_dev_ata_dma_to_memory;
    assign o_dev_chip_io_addr = chip_io_addr;
    assign o_dev_chip_io_vld = chip_io_vld;
    assign o_dev_chip_io_we = chip_io_we;
    assign o_dev_cs_com2_n = cs_com2_n;
    assign o_dev_cs_com3_n = cs_com3_n;
    assign o_dev_cs_com4_n = cs_com4_n;
    assign o_dev_cs_com_n = cs_com_n;
    assign o_dev_cs_dma_n = cs_dma_n;
    assign o_dev_cs_ide_n = cs_ide_n;
    assign o_dev_cs_lpt2_n = cs_lpt2_n;
    assign o_dev_cs_lpt_n = cs_lpt_n;
    assign o_dev_cs_pci_n = cs_pci_n;
    assign o_dev_cs_pic_m_n = cs_pic_m_n;
    assign o_dev_cs_pic_s_n = cs_pic_s_n;
    assign o_dev_cs_pit_n = cs_pit_n;
    assign o_dev_cs_ps2_n = cs_ps2_n;
    assign o_dev_cs_rtc_n = cs_rtc_n;
    assign o_dev_cs_sysport_n = cs_sysport_n;
    assign dma_master_addr = i_dev_dma_master_addr;
    assign o_dev_dma_master_rdata = dma_master_rdata;
    assign o_dev_dma_master_ready = dma_master_ready;
    assign dma_master_valid = i_dev_dma_master_valid;
    assign dma_master_wdata = i_dev_dma_master_wdata;
    assign dma_master_we = i_dev_dma_master_we;
    assign o_dev_i_bus_be_n = i_bus_be_n;
    assign o_dev_i_bus_data_write = i_bus_data_write;
    assign o_dev_i_pic_inta = i_pic_inta;
    assign o_dev_i_ps2_aux_clk_in = i_ps2_aux_clk_in;
    assign o_dev_i_ps2_aux_dat_in = i_ps2_aux_dat_in;
    assign o_dev_i_ps2_kbd_clk_in = i_ps2_kbd_clk_in;
    assign o_dev_i_ps2_kbd_dat_in = i_ps2_kbd_dat_in;
    assign o_dev_i_sdio_cmd_i = i_sdio_cmd_i;
    assign o_dev_i_sdio_dat_i = i_sdio_dat_i;
    assign o_dev_i_sdram_rdata = i_sdram_rdata;
    assign ide_irq = i_dev_ide_irq;
    assign inta_vector_m = i_dev_inta_vector_m;
    assign inta_vector_s = i_dev_inta_vector_s;
    assign intr_m = i_dev_intr_m;
    assign intr_s = i_dev_intr_s;
    assign o_dev_ir_m = ir_m;
    assign o_dev_is_vga_io_access = is_vga_io_access;
    assign o_dev_mux_be_act = mux_be_act;
    assign o_dev_mux_valid = mux_valid;
    assign o_dev_mux_wdata = mux_wdata;
    assign o_dev_mux_we = mux_we;
    assign o_fast_reset = i_dev_o_fast_reset;
    assign o_pci_vga_active = i_dev_o_pci_vga_active;
    assign o_pci_vga_hsync = i_dev_o_pci_vga_hsync;
    assign o_pci_vga_rgb = i_dev_o_pci_vga_rgb;
    assign o_pci_vga_vsync = i_dev_o_pci_vga_vsync;
    assign o_ps2_aux_clk_oe = i_dev_o_ps2_aux_clk_oe;
    assign o_ps2_aux_clk_out = i_dev_o_ps2_aux_clk_out;
    assign o_ps2_aux_dat_oe = i_dev_o_ps2_aux_dat_oe;
    assign o_ps2_aux_dat_out = i_dev_o_ps2_aux_dat_out;
    assign o_ps2_kbd_clk_oe = i_dev_o_ps2_kbd_clk_oe;
    assign o_ps2_kbd_clk_out = i_dev_o_ps2_kbd_clk_out;
    assign o_ps2_kbd_dat_oe = i_dev_o_ps2_kbd_dat_oe;
    assign o_ps2_kbd_dat_out = i_dev_o_ps2_kbd_dat_out;
    assign o_sdio_clk = i_dev_o_sdio_clk;
    assign o_sdio_cmd_o = i_dev_o_sdio_cmd_o;
    assign o_sdio_cmd_oe = i_dev_o_sdio_cmd_oe;
    assign o_sdio_dat_o = i_dev_o_sdio_dat_o;
    assign o_sdio_dat_oe = i_dev_o_sdio_dat_oe;
    assign o_speaker = i_dev_o_speaker;
    assign pci_cfg_addr = i_dev_pci_cfg_addr;
    assign pci_cfg_be = i_dev_pci_cfg_be;
    assign o_dev_pci_cfg_rdata = pci_cfg_rdata;
    assign pci_cfg_valid = i_dev_pci_cfg_valid;
    assign pci_cfg_wdata = i_dev_pci_cfg_wdata;
    assign pci_cfg_write = i_dev_pci_cfg_write;
    assign pci_dma_addr = i_dev_pci_dma_addr;
    assign pci_dma_be = i_dev_pci_dma_be;
    assign o_dev_pci_dma_error = pci_dma_error;
    assign o_dev_pci_dma_ready = pci_dma_ready;
    assign pci_dma_valid = i_dev_pci_dma_valid;
    assign pci_dma_wdata = i_dev_pci_dma_wdata;
    assign pci_dma_write = i_dev_pci_dma_write;
    assign o_dev_pci_elcr = pci_elcr;
    assign o_dev_pci_ide_addr = pci_ide_addr;
    assign pci_ide_bars = i_dev_pci_ide_bars;
    assign o_dev_pci_ide_bm_be = pci_ide_bm_be;
    assign o_dev_pci_ide_bm_hit = pci_ide_bm_hit;
    assign pci_ide_bm_rdata = i_dev_pci_ide_bm_rdata;
    assign o_dev_pci_ide_bm_select = pci_ide_bm_select;
    assign o_dev_pci_ide_bm_wdata = pci_ide_bm_wdata;
    assign pci_ide_busy = i_dev_pci_ide_busy;
    assign pci_ide_command = i_dev_pci_ide_command;
    assign o_dev_pci_ide_native_irq = pci_ide_native_irq;
    assign pci_ide_raw_cfg = i_dev_pci_ide_raw_cfg;
    assign o_dev_pci_ide_select = pci_ide_select;
    assign o_dev_pic_cascade_selected = pic_cascade_selected;
    assign o_dev_pic_slave_ir_merged = pic_slave_ir_merged;
    assign pit_out0 = i_dev_pit_out0;
    assign pit_out1_unused = i_dev_pit_out1_unused;
    assign pit_out2 = i_dev_pit_out2;
    assign ps2_aux_irq = i_dev_ps2_aux_irq;
    assign ps2_kbd_irq = i_dev_ps2_kbd_irq;
    assign r_com = i_dev_r_com;
    assign r_com2 = i_dev_r_com2;
    assign r_com3 = i_dev_r_com3;
    assign r_com4 = i_dev_r_com4;
    assign r_dma = i_dev_r_dma;
    assign r_ide = i_dev_r_ide;
    assign r_lpt = i_dev_r_lpt;
    assign r_lpt2 = i_dev_r_lpt2;
    assign r_pci = i_dev_r_pci;
    assign r_pic_m = i_dev_r_pic_m;
    assign r_pic_s = i_dev_r_pic_s;
    assign r_pit = i_dev_r_pit;
    assign r_ps2 = i_dev_r_ps2;
    assign r_rtc = i_dev_r_rtc;
    assign r_sysport = i_dev_r_sysport;
    assign o_dev_rd_com2_n = rd_com2_n;
    assign o_dev_rd_com3_n = rd_com3_n;
    assign o_dev_rd_com4_n = rd_com4_n;
    assign o_dev_rd_com_n = rd_com_n;
    assign o_dev_rd_dma_n = rd_dma_n;
    assign o_dev_rd_ide_n = rd_ide_n;
    assign o_dev_rd_lpt2_n = rd_lpt2_n;
    assign o_dev_rd_lpt_n = rd_lpt_n;
    assign o_dev_rd_pci_n = rd_pci_n;
    assign o_dev_rd_pic_m_n = rd_pic_m_n;
    assign o_dev_rd_pic_s_n = rd_pic_s_n;
    assign o_dev_rd_pit_n = rd_pit_n;
    assign o_dev_rd_ps2_n = rd_ps2_n;
    assign o_dev_rd_rtc_n = rd_rtc_n;
    assign o_dev_rd_sysport_n = rd_sysport_n;
    assign rtc_irq = i_dev_rtc_irq;
    assign rtc_nmi_mask = i_dev_rtc_nmi_mask;
    assign sysport_a20_en = i_dev_sysport_a20_en;
    assign vga_addr = i_dev_vga_addr;
    assign vga_bank = i_dev_vga_bank;
    assign vga_be = i_dev_vga_be;
    assign vga_cfg_rdata = i_dev_vga_cfg_rdata;
    assign o_dev_vga_cfg_select = vga_cfg_select;
    assign vga_command = i_dev_vga_command;
    assign vga_io_rdata = i_dev_vga_io_rdata;
    assign vga_io_ready = i_dev_vga_io_ready;
    assign vga_legacy_addr = i_dev_vga_legacy_addr;
    assign vga_legacy_wdata = i_dev_vga_legacy_wdata;
    assign vga_legacy_write = i_dev_vga_legacy_write;
    assign vga_lfb_base = i_dev_vga_lfb_base;
    assign o_dev_vga_ready = vga_ready;
    assign vga_rom_base = i_dev_vga_rom_base;
    assign vga_rom_enable = i_dev_vga_rom_enable;
    assign vga_valid = i_dev_vga_valid;
    assign vga_wdata = i_dev_vga_wdata;
    assign vga_write = i_dev_vga_write;
    assign o_dev_wr_com2_n = wr_com2_n;
    assign o_dev_wr_com3_n = wr_com3_n;
    assign o_dev_wr_com4_n = wr_com4_n;
    assign o_dev_wr_com_n = wr_com_n;
    assign o_dev_wr_dma_n = wr_dma_n;
    assign o_dev_wr_ide_n = wr_ide_n;
    assign o_dev_wr_lpt2_n = wr_lpt2_n;
    assign o_dev_wr_lpt_n = wr_lpt_n;
    assign o_dev_wr_pci_n = wr_pci_n;
    assign o_dev_wr_pic_m_n = wr_pic_m_n;
    assign o_dev_wr_pic_s_n = wr_pic_s_n;
    assign o_dev_wr_pit_n = wr_pit_n;
    assign o_dev_wr_ps2_n = wr_ps2_n;
    assign o_dev_wr_rtc_n = wr_rtc_n;
    assign o_dev_wr_sysport_n = wr_sysport_n;
endmodule
