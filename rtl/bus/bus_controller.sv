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
//  Updated at : 2026-12-29 13:02:32 (UTC+0)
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
    parameter bit P_ENABLE_PCI_VGA = 1'b0 // Enables PCI VGA support
) (
    // =========================
    // CPU bus interface
    // =========================
    input  logic [31: 0]  i_bus_address, // Bus address
    input  logic [31: 0]  i_bus_data_write, // Bus write data
    output logic [31: 0]  o_bus_data_read, // Bus read data
    input  logic          i_bus_valid, // Indicates a valid bus transfer
    input  logic          i_bus_write_enable, // Enables bus write
    input  logic          i_bus_io_access, // Bus I/O access
    input  logic [3: 0]   i_bus_be_n, // Bus byte enable (active-low)
    output logic          o_bus_ready, // Indicates readiness for bus
    output logic          o_bus_busy, // Indicates bus is busy
    // =========================
    // BIOS ROM interface
    // =========================
    input  logic [31: 0]  i_bios_rdata, // BIOS read data
    input  logic          i_bios_ready, // Indicates readiness for BIOS
    output logic [16: 0]  o_bios_addr, // BIOS address
    output logic          o_bios_req, // BIOS request
    output logic          o_bios_we, // BIOS write enable
    output logic [ 3: 0]  o_bios_wstrb, // BIOS write byte strobes
    output logic [31: 0]  o_bios_wdata, // BIOS write data
    // =========================
    // Extended BIOS ROM interface
    // =========================
    input  logic [31: 0]  i_ext_bios_rdata, // External BIOS read data
    input  logic          i_ext_bios_ready, // Indicates readiness for external BIOS
    output logic [16: 0]  o_ext_bios_addr, // External BIOS address
    output logic          o_ext_bios_req, // External BIOS request
    output logic          o_ext_bios_rom, // External BIOS ROM
    output logic          o_ext_bios_we, // External BIOS write enable
    output logic [3: 0]   o_ext_bios_wstrb, // External BIOS write byte strobes
    output logic [31: 0]  o_ext_bios_wdata, // External BIOS write data
    // =========================
    // SDRAM interface
    // =========================
    input  logic [31: 0]  i_sdram_rdata, // SDRAM read data
    input  logic          i_sdram_ready, // Indicates readiness for SDRAM
    input  logic          i_sdram_busy, // Indicates SDRAM is busy
    output logic          o_sdram_en, // Enables SDRAM
    output logic          o_sdram_we, // SDRAM write enable
    output logic [23: 0]  o_sdram_addr_off, // SDRAM address offset
    output logic [31: 0]  o_sdram_wdata, // SDRAM write data
    output logic [3: 0]   o_sdram_be_n, // SDRAM byte enable (active-low)
    // =========================
    // VGA VRAM interface
    // =========================
    output logic          o_vga_mem_en_w, // VGA memory enable write
    output logic          o_vga_mem_en_r, // VGA memory enable read
    output logic [19: 0]  o_vga_mem_addr, // VGA memory address
    output logic [7: 0]   o_vga_mem_data_w, // VGA memory data write
    input  logic [7: 0]   i_vga_mem_data_r, // VGA memory data read
    // =========================
    // VGA I/O interface
    // =========================
    output logic          o_vga_io_en_w, // VGA I/O enable write
    output logic          o_vga_io_en_r, // VGA I/O enable read
    output logic [15: 0]  o_vga_io_addr, // VGA I/O address
    output logic [7: 0]   o_vga_io_data_w, // VGA I/O data write
    input  logic [7: 0]   i_vga_io_data_r, // VGA I/O data read
    // =========================
    // Interrupt output
    // =========================
    output logic          o_pic_intr, // Pic interrupt
    input  logic          i_pic_inta, // Pic inta
    // =========================
    // NMI and interrupt vector
    // =========================
    input  logic          i_nmi_ext, // Nmi external
    output logic          o_nmi, // Nmi
    output logic [7: 0]   o_pic_inta_vector, // Pic inta vector
    // =========================
    // Device interfaces
    output logic [15: 0]  o_dev_chip_io_addr, // Device chip I/O address
    output logic          o_dev_chip_io_vld, // Device chip I/O vld
    output logic          o_dev_chip_io_we, // Device chip I/O write enable
    output logic          o_dev_cs_com2_n, // Device chip select com2 (active-low)
    output logic          o_dev_cs_com3_n, // Device chip select com3 (active-low)
    output logic          o_dev_cs_com4_n, // Device chip select com4 (active-low)
    output logic          o_dev_cs_com_n, // Device chip select com (active-low)
    output logic          o_dev_cs_dma_n, // Device chip select DMA (active-low)
    output logic          o_dev_cs_ide_n, // Device chip select IDE (active-low)
    output logic          o_dev_cs_lpt2_n, // Device chip select lpt2 (active-low)
    output logic          o_dev_cs_lpt_n, // Device chip select lpt (active-low)
    output logic          o_dev_cs_pci_n, // Device chip select PCI (active-low)
    output logic          o_dev_cs_pic_m_n, // Device chip select pic m (active-low)
    output logic          o_dev_cs_pic_s_n, // Device chip select pic s (active-low)
    output logic          o_dev_cs_pit_n, // Device chip select PIT (active-low)
    output logic          o_dev_cs_ps2_n, // Device chip select PS/2 (active-low)
    output logic          o_dev_cs_rtc_n, // Device chip select rtc (active-low)
    output logic          o_dev_cs_sysport_n, // Device chip select sysport (active-low)
    input  logic [31: 0]  i_dev_dma_master_addr, // Device DMA master address
    output logic [ 7: 0]  o_dev_dma_master_rdata, // Device DMA master read data
    output logic          o_dev_dma_master_ready, // Indicates readiness for device DMA master
    input  logic          i_dev_dma_master_valid, // Indicates a valid device DMA master transfer
    input  logic [ 7: 0]  i_dev_dma_master_wdata, // Device DMA master write data
    input  logic          i_dev_dma_master_we, // Device DMA master write enable
    input  logic          i_dev_ide_irq, // Device IDE interrupt
    input  logic [ 7: 0]  i_dev_inta_vector_m, // Device inta vector m
    input  logic [ 7: 0]  i_dev_inta_vector_s, // Device inta vector s
    input  logic          i_dev_intr_m, // Device interrupt m
    input  logic          i_dev_intr_s, // Device interrupt s
    output logic [ 7: 0]  o_dev_ir_m, // Device ir m
    output logic          o_dev_is_vga_io_access, // Device is VGA I/O access
    output logic [ 3: 0]  o_dev_mux_be_act, // Device mux byte enable act
    output logic          o_dev_mux_valid, // Indicates a valid device mux transfer
    output logic [31: 0]  o_dev_mux_wdata, // Device mux write data
    output logic          o_dev_mux_we, // Device mux write enable
    input  logic          i_dev_pci_vga_active, // Device PCI VGA active
    input  logic [23: 0]  i_dev_pci_cfg_addr, // Device PCI configuration address
    input  logic [3: 0]   i_dev_pci_cfg_be, // Device PCI configuration byte enable
    output logic [31: 0]  o_dev_pci_cfg_rdata, // Device PCI configuration read data
    input  logic          i_dev_pci_cfg_valid, // Indicates a valid device PCI configuration transfer
    input  logic [31: 0]  i_dev_pci_cfg_wdata, // Device PCI configuration write data
    input  logic          i_dev_pci_cfg_write, // Device PCI configuration write
    input  logic [31: 0]  i_dev_pci_dma_addr, // Device PCI DMA address
    input  logic [3: 0]   i_dev_pci_dma_be, // Device PCI DMA byte enable
    output logic          o_dev_pci_dma_error, // Device PCI DMA error
    output logic          o_dev_pci_dma_ready, // Indicates readiness for device PCI DMA
    input  logic          i_dev_pci_dma_valid, // Indicates a valid device PCI DMA transfer
    input  logic [31: 0]  i_dev_pci_dma_wdata, // Device PCI DMA write data
    input  logic          i_dev_pci_dma_write, // Device PCI DMA write
    output logic [15: 0]  o_dev_pci_elcr, // Device PCI elcr
    output logic [15: 0]  o_dev_pci_ide_addr, // Device PCI IDE address
    input  logic [191: 0] i_dev_pci_ide_bars, // Device PCI IDE bars
    output logic [3: 0]   o_dev_pci_ide_bm_be, // Device PCI IDE bm byte enable
    output logic          o_dev_pci_ide_bm_hit, // Device PCI IDE bm hit
    input  logic [31: 0]  i_dev_pci_ide_bm_rdata, // Device PCI IDE bm read data
    output logic          o_dev_pci_ide_bm_select, // Device PCI IDE bm select
    output logic [31: 0]  o_dev_pci_ide_bm_wdata, // Device PCI IDE bm write data
    input  logic          i_dev_pci_ide_busy, // Indicates device PCI IDE is busy
    input  logic [2: 0]   i_dev_pci_ide_command, // Device PCI IDE command
    output logic          o_dev_pci_ide_native_irq, // Device PCI IDE native interrupt
    input  logic [31: 0]  i_dev_pci_ide_raw_cfg, // Device PCI IDE raw configuration
    output logic          o_dev_pci_ide_select, // Device PCI IDE select
    output logic          o_dev_pic_cascade_selected, // Device pic cascade selected
    output logic [ 7: 0]  o_dev_pic_slave_ir_merged, // Device pic slave ir merged
    input  logic          i_dev_pit_out0, // Device PIT channel 0 output
    input  logic          i_dev_ps2_aux_irq, // Device PS/2 auxiliary interrupt
    input  logic          i_dev_ps2_kbd_irq, // Device PS/2 keyboard interrupt
    input  logic [ 7: 0]  i_dev_r_com, // Device read com
    input  logic [ 7: 0]  i_dev_r_com2, // Device read com2
    input  logic [ 7: 0]  i_dev_r_com3, // Device read com3
    input  logic [ 7: 0]  i_dev_r_com4, // Device read com4
    input  logic [ 7: 0]  i_dev_r_dma, // Device read DMA
    input  logic [15: 0]  i_dev_r_ide, // Device read IDE
    input  logic [ 7: 0]  i_dev_r_lpt, // Device read lpt
    input  logic [ 7: 0]  i_dev_r_lpt2, // Device read lpt2
    input  logic [31: 0]  i_dev_r_pci, // Device read PCI
    input  logic [ 7: 0]  i_dev_r_pic_m, // Device read pic m
    input  logic [ 7: 0]  i_dev_r_pic_s, // Device read pic s
    input  logic [ 7: 0]  i_dev_r_pit, // Device read pit
    input  logic [ 7: 0]  i_dev_r_ps2, // Device read PS/2
    input  logic [ 7: 0]  i_dev_r_rtc, // Device read rtc
    input  logic [ 7: 0]  i_dev_r_sysport, // Device read sysport
    output logic          o_dev_rd_com2_n, // Device read com2 (active-low)
    output logic          o_dev_rd_com3_n, // Device read com3 (active-low)
    output logic          o_dev_rd_com4_n, // Device read com4 (active-low)
    output logic          o_dev_rd_com_n, // Device read com (active-low)
    output logic          o_dev_rd_dma_n, // Device read DMA (active-low)
    output logic          o_dev_rd_ide_n, // Device read IDE (active-low)
    output logic          o_dev_rd_lpt2_n, // Device read lpt2 (active-low)
    output logic          o_dev_rd_lpt_n, // Device read lpt (active-low)
    output logic          o_dev_rd_pci_n, // Device read PCI (active-low)
    output logic          o_dev_rd_pic_m_n, // Device read pic m (active-low)
    output logic          o_dev_rd_pic_s_n, // Device read pic s (active-low)
    output logic          o_dev_rd_pit_n, // Device read PIT (active-low)
    output logic          o_dev_rd_ps2_n, // Device read PS/2 (active-low)
    output logic          o_dev_rd_rtc_n, // Device read rtc (active-low)
    output logic          o_dev_rd_sysport_n, // Device read sysport (active-low)
    input  logic          i_dev_rtc_irq, // Device rtc interrupt
    input  logic          i_dev_rtc_nmi_mask, // Device rtc nmi mask
    input  logic          i_dev_sysport_a20_en, // Enables device sysport a20
    input  logic [31: 0]  i_dev_vga_addr, // Device VGA address
    input  logic [15: 0]  i_dev_vga_bank, // Device VGA bank
    input  logic [3: 0]   i_dev_vga_be, // Device VGA byte enable
    input  logic [31: 0]  i_dev_vga_cfg_rdata, // Device VGA configuration read data
    output logic          o_dev_vga_cfg_select, // Device VGA configuration select
    input  logic [2: 0]   i_dev_vga_command, // Device VGA command
    input  logic [15: 0]  i_dev_vga_io_rdata, // Device VGA I/O read data
    input  logic          i_dev_vga_io_ready, // Indicates readiness for device VGA I/O
    input  logic [15: 0]  i_dev_vga_legacy_addr, // Device VGA legacy address
    input  logic [7: 0]   i_dev_vga_legacy_wdata, // Device VGA legacy write data
    input  logic          i_dev_vga_legacy_write, // Device VGA legacy write
    input  logic [31: 0]  i_dev_vga_lfb_base, // Device VGA lfb base
    output logic          o_dev_vga_ready, // Indicates readiness for device VGA
    input  logic [31: 0]  i_dev_vga_rom_base, // Device VGA ROM base
    input  logic          i_dev_vga_rom_enable, // Enables device VGA ROM
    input  logic          i_dev_vga_valid, // Indicates a valid device VGA transfer
    input  logic [31: 0]  i_dev_vga_wdata, // Device VGA write data
    input  logic          i_dev_vga_write, // Device VGA write
    output logic          o_dev_wr_com2_n, // Device write com2 (active-low)
    output logic          o_dev_wr_com3_n, // Device write com3 (active-low)
    output logic          o_dev_wr_com4_n, // Device write com4 (active-low)
    output logic          o_dev_wr_com_n, // Device write com (active-low)
    output logic          o_dev_wr_dma_n, // Device write DMA (active-low)
    output logic          o_dev_wr_ide_n, // Device write IDE (active-low)
    output logic          o_dev_wr_lpt2_n, // Device write lpt2 (active-low)
    output logic          o_dev_wr_lpt_n, // Device write lpt (active-low)
    output logic          o_dev_wr_pci_n, // Device write PCI (active-low)
    output logic          o_dev_wr_pic_m_n, // Device write pic m (active-low)
    output logic          o_dev_wr_pic_s_n, // Device write pic s (active-low)
    output logic          o_dev_wr_pit_n, // Device write PIT (active-low)
    output logic          o_dev_wr_ps2_n, // Device write PS/2 (active-low)
    output logic          o_dev_wr_rtc_n, // Device write rtc (active-low)
    output logic          o_dev_wr_sysport_n, // Device write sysport (active-low)
    // Clock and reset
    // =========================
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);

    // ============================================================
    // memory address range definitions (32-bit address space)
    // ============================================================
    localparam logic [31: 0] LP_MEM_END_RAM         = 32'h0009_FFFF; // Memory end RAM constant
    localparam logic [31: 0] LP_MEM_BASE_VRAM       = 32'h000A_0000; // Memory base video memory constant
    localparam logic [31: 0] LP_MEM_END_VRAM        = 32'h000B_FFFF; // Memory end video memory constant
    localparam logic [31: 0] LP_MEM_BASE_EXT_BIOS   = 32'h000C_0000; // Memory base external BIOS constant
    localparam logic [31: 0] LP_MEM_END_EXT_BIOS    = 32'h000D_FFFF; // Memory end external BIOS constant
    // E0000鈥揊FFFF: 128KiB system BIOS (SeaBIOS)
    localparam logic [31: 0] LP_MEM_BASE_SYS_BIOS   = 32'h000E_0000; // Memory base sys BIOS constant
    localparam logic [31: 0] LP_MEM_END_SYS_BIOS    = 32'h000F_FFFF; // Memory end sys BIOS constant
    // SeaBIOS flash alias at top of 4GiB (BIOS_SRC_OFFSET path)
    localparam logic [31: 0] LP_MEM_BASE_BIOS_HI    = 32'hFFFE_0000; // Memory base BIOS hi constant
    localparam logic [31: 0] LP_MEM_BASE_EXT_RAM = 32'h0010_0000; // Memory base external RAM constant
    localparam logic [31: 0] LP_MEM_END_EXT_RAM  = 32'h00FF_FFFF; // Memory end external RAM constant
    localparam logic [31: 0] LP_MEM_BASE_SDRAM      = 32'h0100_0000; // Memory base SDRAM constant
    localparam logic [31: 0] LP_MEM_END_SDRAM       = 32'h01FF_FFFF; // Memory end SDRAM constant

    // ============================================================
    // I/O port address range definitions (16-bit address space)
    // ============================================================
    localparam logic [15: 0] LP_IO_BASE_VGA         = 16'h03B0; // I/O base VGA constant
    localparam logic [15: 0] LP_IO_END_VGA          = 16'h03DF; // I/O end VGA constant

    // ============================================================
    // address decode signals
    // ============================================================
    logic is_io_access;
    logic is_ram_access;
    logic is_sdram_access;
    logic is_vga_io_access;
    wire logic is_other_io_access = is_io_access && !is_vga_io_access;
    wire logic sysport_a20_en = i_dev_sysport_a20_en;
    logic [31: 0] decode_addr;
    wire logic decode_ram_low_hit = (decode_addr <= LP_MEM_END_RAM);
    wire logic decode_ext_ram_hit = (decode_addr >= LP_MEM_BASE_EXT_RAM) &&
                             (decode_addr <= (P_ENABLE_PCI_VGA ? 32'h00BF_FFFF : LP_MEM_END_EXT_RAM));
    wire logic decode_vram_hit = (decode_addr >= LP_MEM_BASE_VRAM) &&
                             (decode_addr <= LP_MEM_END_VRAM);
    wire logic decode_ext_bios_hit = (decode_addr >= LP_MEM_BASE_EXT_BIOS) &&
                             (decode_addr <= LP_MEM_END_EXT_BIOS);
    wire logic decode_sys_bios_hit = (decode_addr >= LP_MEM_BASE_SYS_BIOS) &&
                             (decode_addr <= LP_MEM_END_SYS_BIOS);
    wire logic decode_bios_hi_hit = (decode_addr >= LP_MEM_BASE_BIOS_HI);
    wire logic decode_sdram_hit = (decode_addr >= LP_MEM_BASE_SDRAM) &&
                             (decode_addr <= (P_ENABLE_PCI_VGA ? 32'h01BF_FFFF : LP_MEM_END_SDRAM));
    wire logic is_main_mem_access = is_ram_access | is_sdram_access;
    wire logic [19: 0] vram_offset = decode_addr[19: 0] - LP_MEM_BASE_VRAM[19: 0];
    logic chip_sel_gate;
    logic chip_rd_gate;
    logic chip_wr_gate;
    logic [15: 0] chip_io_addr;
    wire logic io_pic_m_range_hit = (chip_io_addr >= 16'h0020) &&
                                (chip_io_addr <= 16'h0021);
    wire logic io_pic_s_range_hit = (chip_io_addr >= 16'h00A0) &&
                                (chip_io_addr <= 16'h00A1);
    wire logic io_com1_range_hit = (chip_io_addr >= 16'h03F8) &&
                                (chip_io_addr <= 16'h03FF);
    wire logic io_com2_range_hit = (chip_io_addr >= 16'h02F8) &&
                                (chip_io_addr <= 16'h02FF);
    wire logic io_com3_range_hit = (chip_io_addr >= 16'h03E8) &&
                                (chip_io_addr <= 16'h03EF);
    wire logic io_com4_range_hit = (chip_io_addr >= 16'h02E8) &&
                                (chip_io_addr <= 16'h02EF);
    wire logic io_lpt1_range_hit = (chip_io_addr >= 16'h0378) &&
                                (chip_io_addr <= 16'h037F);
    wire logic io_lpt2_range_hit = (chip_io_addr >= 16'h0278) &&
                                (chip_io_addr <= 16'h027F);
    wire logic io_vga_range_hit = (chip_io_addr >= LP_IO_BASE_VGA) &&
                            (chip_io_addr <= LP_IO_END_VGA);
    wire logic io_chipset_low_hit = (chip_io_addr <= 16'h000F);
    wire logic io_chipset_dma_hit = ((chip_io_addr >= 16'h0080) && (chip_io_addr <= 16'h008F)) ||
                                ((chip_io_addr >= 16'h00C0) && (chip_io_addr <= 16'h00DF));
    wire logic io_chipset_pic_hit = io_pic_m_range_hit | io_pic_s_range_hit;
    wire logic io_chipset_pit_hit = (chip_io_addr >= 16'h0040) &&
                                (chip_io_addr <= 16'h0043);
    wire logic io_chipset_kbd_hit = (chip_io_addr == 16'h0060) ||
                                (chip_io_addr == 16'h0064);
    wire logic io_chipset_rtc_hit = (chip_io_addr >= 16'h0070) &&
                                (chip_io_addr <= 16'h0071);
    wire logic [2: 0] pci_ide_command = i_dev_pci_ide_command;
    wire logic [191: 0] pci_ide_bars = i_dev_pci_ide_bars;
    logic pci_ide_native, pci_ide_busy, pci_ide_hit;
    logic pci_ide_cmd_hit, pci_ide_ctrl_hit, pci_ide_bm_hit;
    wire logic [15: 0] pci_ide_addr = pci_ide_ctrl_hit ? 16'h03F6 :
                          pci_ide_native ? {13'h03E, chip_io_addr[2: 0]} : chip_io_addr;
    logic [31: 0] pci_ide_bm_rdata, pci_ide_bm_wdata;
    wire logic pci_ide_bm_select = chip_io_addr[2];
    logic pci_ide_legacy_irq, pci_ide_native_irq;
    wire logic pci_elcr_hit = chip_io_addr == 16'h04D0 || chip_io_addr == 16'h04D1;
    logic [7: 0] pci_elcr_rdata;
    logic [15: 0] pci_irq_lines, pci_elcr;
    logic pci_dma_valid, pci_dma_write, pci_dma_ready, pci_dma_error;
    logic pci_dma_selected, pci_dma_addr_valid;
    logic [31: 0] pci_dma_addr, pci_dma_wdata;
    wire logic [3: 0] pci_dma_be = i_dev_pci_dma_be;
    wire logic ide_irq = i_dev_ide_irq;
    logic pci_cfg_valid;
    wire logic pci_cfg_write = i_dev_pci_cfg_write;
    logic [23: 0] pci_cfg_addr;
    wire logic [3: 0] pci_cfg_be = i_dev_pci_cfg_be;
    wire logic [31: 0] pci_cfg_wdata = i_dev_pci_cfg_wdata;
    logic [31: 0] pci_cfg_rdata;
    logic [31: 0] pci_ide_rdata;
    logic pci_ide_select;
    wire logic io_chipset_ide_hit = pci_ide_hit;
    wire logic io_chipset_lpt_hit = io_lpt1_range_hit | io_lpt2_range_hit;
    wire logic io_chipset_uart_hit = io_com1_range_hit | io_com2_range_hit |
                                io_com3_range_hit | io_com4_range_hit;
    wire logic io_chipset_sysport_hit = (chip_io_addr == 16'h0061) ||
                                (chip_io_addr == 16'h0092);
    wire logic io_chipset_dbgcon_hit = (chip_io_addr == 16'h0402);
    wire logic io_chipset_pci_hit = (chip_io_addr >= 16'h0CF8) &&
                                (chip_io_addr <= 16'h0CFF);
    wire logic io_chipset_system_hit = pci_elcr_hit | io_chipset_low_hit | io_chipset_dma_hit |
                               io_chipset_pic_hit | io_chipset_pit_hit |
                               io_chipset_kbd_hit | io_chipset_rtc_hit |
                               io_chipset_sysport_hit | io_chipset_dbgcon_hit;
    wire logic io_chipset_periph_hit = io_chipset_ide_hit | io_chipset_lpt_hit |
                               io_chipset_pci_hit;
    wire logic io_chipset_serial_hit = io_chipset_uart_hit;
    logic chipset_hit_system;
    logic chipset_hit_serial;
    logic chipset_hit_storage;
    wire logic chipset_hit_any = chipset_hit_system | chipset_hit_serial | chipset_hit_storage;
    wire logic hit_ide_range = (chip_io_addr >= 16'h01F0) &&
                                (chip_io_addr <= 16'h01F7);
    wire logic hit_ide_ctrl = (chip_io_addr == 16'h03F6);

    wire logic         dma_master_valid = i_dev_dma_master_valid;
    wire logic         dma_master_we = i_dev_dma_master_we;
    logic         dma_selected;
    wire logic [31: 0] dma_master_addr = i_dev_dma_master_addr;
    wire logic [ 7: 0] dma_master_wdata = i_dev_dma_master_wdata;
    wire logic [ 7: 0] dma_master_rdata = i_sdram_rdata[8 * dma_master_addr[1:0] +: 8];
    wire logic         dma_master_ready = dma_selected && i_sdram_ready;
    wire logic         mux_valid = i_bus_valid && !dma_selected && !pci_dma_selected;
    wire logic         mux_we = i_bus_write_enable;
    wire logic         mux_io = i_bus_io_access;
    wire logic [31: 0] mux_addr = i_bus_address;
    wire logic [31: 0] mux_wdata = i_bus_data_write;

    logic vga_selected, vga_valid, vga_write, vga_ready;
    logic [31: 0] vga_addr, vga_wdata, vga_cfg_rdata, vga_lfb_base;
    wire logic [3: 0] vga_be = i_dev_vga_be;
    logic [15: 0] vga_bank, vga_io_rdata;
    wire logic [2: 0] vga_command = i_dev_vga_command;
    wire logic [31: 0] vga_rom_base = i_dev_vga_rom_base;
    logic vga_rom_enable, vga_rom_hit;
    wire logic vga_legacy_write = i_dev_vga_legacy_write;
    wire logic [15: 0] vga_legacy_addr = i_dev_vga_legacy_addr;
    wire logic [7: 0] vga_legacy_wdata = i_dev_vga_legacy_wdata;
    logic vga_cfg_select, vga_io_ready, vga_dispi_hit, vga_lfb_hit, vga_bank_hit;
    localparam logic [23: 0] LP_VRAM_BASE = 24'hC0_0000; // Video memory base constant

    sdram_request_arbiter u_sdram_arbiter (
        .i_isa_valid      (dma_master_valid),
        .i_pci_valid      (pci_dma_valid),
        .i_pci_addr_valid (pci_dma_addr_valid),
        .i_vga_valid      (vga_valid),
        .i_sdram_busy     (i_sdram_busy),
        .i_sdram_ready    (i_sdram_ready),
        .o_isa_selected   (dma_selected),
        .o_pci_selected   (pci_dma_selected),
        .o_vga_selected   (vga_selected),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    assign vga_ready = vga_selected && i_sdram_ready;

    // ============================================================
    // address decode logic
    // ============================================================
    // Distinguish memory access from I/O access
    // In x86 architecture, I/O access uses IN/OUT instructions with dedicated I/O address space
    // CPU distinguishes via i_bus_io_access signal:
    // - i_bus_io_access = 0: memory access
    // - i_bus_io_access = 1: I/O port access (lower 16 bits are I/O port address)

    wire logic is_memory_access = !mux_io;

// A20 gate (system port 0x92 bit 1): when disabled, masks physical bit 20,
// real-mode 1 MiB wraparound matches a real PC with A20 disabled.
assign decode_addr         = sysport_a20_en ? mux_addr : (mux_addr & 32'hFFEF_FFFF);
assign is_ram_access      = is_memory_access && (decode_ram_low_hit | decode_ext_ram_hit);
    wire logic is_vram_access = is_memory_access && decode_vram_hit && !vga_bank_hit &&
                           (!P_ENABLE_PCI_VGA || vga_command[1]);
assign vga_rom_hit = P_ENABLE_PCI_VGA && vga_rom_enable && vga_command[1] &&
                     vga_rom_base != 0 && decode_addr[31:16] == vga_rom_base[31:16];
    wire logic is_ext_bios_access = is_memory_access && (decode_ext_bios_hit || vga_rom_hit);
    wire logic is_sys_bios_access = is_memory_access && (decode_sys_bios_hit | decode_bios_hi_hit);
assign is_sdram_access    = is_memory_access && (decode_sdram_hit || vga_lfb_hit || vga_bank_hit);
assign vga_lfb_hit = P_ENABLE_PCI_VGA && vga_command[1] && vga_lfb_base != 0 &&
                     decode_addr[31:22] == vga_lfb_base[31:22];
assign vga_bank_hit = P_ENABLE_PCI_VGA && i_dev_pci_vga_active && vga_command[1] &&
                      decode_addr[31:16] == 16'h000A;
    wire logic [23: 0] vga_cpu_offset = vga_bank_hit ? LP_VRAM_BASE + {2'b00, vga_bank[5:0], decode_addr[15:0]} :
                                                       LP_VRAM_BASE + {2'b00, decode_addr[21:0]};

assign is_io_access       = mux_io;
assign chip_io_addr       = mux_addr[15: 0];
assign vga_dispi_hit = P_ENABLE_PCI_VGA && (chip_io_addr == 16'h01CE || chip_io_addr == 16'h01CF);
assign is_vga_io_access   = is_io_access && (io_vga_range_hit || vga_dispi_hit) &&
                           (!P_ENABLE_PCI_VGA || vga_command[0]);

    wire logic is_chipset_io = is_other_io_access &
                       (io_chipset_system_hit | io_chipset_periph_hit | io_chipset_serial_hit);
    logic [ 7: 0] chipset_io_rdata;
    wire logic         chipset_io_hit = chip_sel_gate & chipset_hit_any;

    // ============================================================
    // data selection signals
    // ============================================================
    wire logic [31: 0] bios_data_selected = is_sys_bios_access ? i_bios_rdata : 32'h0;
    wire logic [31: 0] ext_bios_data_selected = is_ext_bios_access ? i_ext_bios_rdata : 32'h0;

// Ready signal
wire logic bios_ready_internal = is_sys_bios_access ? i_bios_ready : 1'b0;
wire logic ext_bios_ready_internal = is_ext_bios_access ? i_ext_bios_ready : 1'b0;
wire logic sdram_ready_internal = (is_main_mem_access) ? i_sdram_ready : 1'b0;
wire logic io_ready_internal = is_vga_io_access ? (P_ENABLE_PCI_VGA ? vga_io_ready :
                           (o_vga_io_en_w | o_vga_io_en_r)) : is_other_io_access;
logic vram_rd_pend_r;
logic vram_rd_ready_r;
logic         vram_wr_busy_r;
logic [ 2: 0] vram_wr_count_r;
logic [19: 0] vram_wr_addr_r;
logic [31: 0] vram_wr_wdata_r;
wire logic [ 7: 0] vram_wr_lane_data = (vram_wr_addr_r[ 1: 0] == 2'b01) ? vram_wr_wdata_r[15: 8]  :
                                       (vram_wr_addr_r[ 1: 0] == 2'b10) ? vram_wr_wdata_r[23: 16] :
                                       (vram_wr_addr_r[ 1: 0] == 2'b11) ? vram_wr_wdata_r[31: 24] :
                                                                          vram_wr_wdata_r[ 7: 0];
wire logic [ 3: 0] mux_be_act = ~i_bus_be_n;
wire logic [ 7: 0] io_byte_data = is_vga_io_access ? i_vga_io_data_r :
                                                     (chipset_io_hit ? chipset_io_rdata : 8'hFF);

    wire logic vram_write_access = is_vram_access & mux_valid & mux_we;
    wire logic vram_read_access = is_vram_access & mux_valid & ~mux_we;
wire logic [ 2: 0] vram_be_count = {2'b0, mux_be_act[0]} + {2'b0, mux_be_act[1]} +
                       {2'b0, mux_be_act[2]} + {2'b0, mux_be_act[3]};

wire logic vram_ready_internal = vram_wr_busy_r ? (vram_wr_count_r == 3'd1) :
                             ((vram_write_access) ? (vram_be_count <= 3'd1) :
                                                    vram_rd_ready_r);

wire logic         chip_io_vld = mux_valid && mux_io && is_chipset_io;
wire logic         chip_io_we = mux_we;


logic [ 7: 0] r_dma, r_pic_m, r_pic_s, r_pit, r_ps2, r_sysport, r_rtc, r_com, r_com2, r_com3, r_com4, r_lpt, r_lpt2;
wire logic [15: 0] r_ide = i_dev_r_ide;
wire logic [31: 0] r_pci = i_dev_r_pci;

wire logic hit_dma = io_chipset_low_hit | io_chipset_dma_hit;
wire logic hit_pic_m = io_pic_m_range_hit;
wire logic hit_pic_s = io_pic_s_range_hit;
wire logic hit_pit = io_chipset_pit_hit;
wire logic hit_ps2 = io_chipset_kbd_hit;
wire logic hit_sysport = io_chipset_sysport_hit;
wire logic hit_rtc = io_chipset_rtc_hit;
wire logic hit_com = io_com1_range_hit;
wire logic hit_com2 = io_com2_range_hit;
wire logic hit_com3 = io_com3_range_hit;
wire logic hit_com4 = io_com4_range_hit;
wire logic hit_lpt = io_lpt1_range_hit;
wire logic hit_lpt2 = io_lpt2_range_hit;
wire logic hit_ide = io_chipset_ide_hit;
wire logic hit_pci = io_chipset_pci_hit;

assign chipset_hit_system  = pci_elcr_hit | hit_dma | hit_pic_m | hit_pic_s | hit_pit |
                             hit_ps2 | hit_sysport | hit_rtc;
assign chipset_hit_serial  = hit_com | hit_com2 | hit_com3 | hit_com4 |
                             hit_lpt | hit_lpt2;
assign chipset_hit_storage = hit_ide | hit_pci;

wire logic cs_dma_n = !(chip_sel_gate & hit_dma);
wire logic rd_dma_n = !(chip_rd_gate & hit_dma);
wire logic wr_dma_n = !(chip_wr_gate & hit_dma);

wire logic cs_pic_m_n = !(chip_sel_gate & hit_pic_m);
wire logic rd_pic_m_n = !(chip_rd_gate & hit_pic_m);
wire logic wr_pic_m_n = !(chip_wr_gate & hit_pic_m);

wire logic cs_pic_s_n = !(chip_sel_gate & hit_pic_s);
wire logic rd_pic_s_n = !(chip_rd_gate & hit_pic_s);
wire logic wr_pic_s_n = !(chip_wr_gate & hit_pic_s);

wire logic cs_pit_n = !(chip_sel_gate & hit_pit);
wire logic rd_pit_n = !(chip_rd_gate & hit_pit);
wire logic wr_pit_n = !(chip_wr_gate & hit_pit);

wire logic cs_ps2_n = !(chip_sel_gate & hit_ps2);
wire logic rd_ps2_n = !(chip_rd_gate & hit_ps2);
wire logic wr_ps2_n = !(chip_wr_gate & hit_ps2);

wire logic cs_sysport_n = !(chip_sel_gate & hit_sysport);
wire logic rd_sysport_n = !(chip_rd_gate & hit_sysport);
wire logic wr_sysport_n = !(chip_wr_gate & hit_sysport);

wire logic cs_rtc_n = !(chip_sel_gate & hit_rtc);
wire logic rd_rtc_n = !(chip_rd_gate & hit_rtc);
wire logic wr_rtc_n = !(chip_wr_gate & hit_rtc);

wire logic cs_com_n = !(chip_sel_gate & hit_com);
wire logic rd_com_n = !(chip_rd_gate & hit_com);
wire logic wr_com_n = !(chip_wr_gate & hit_com);

wire logic cs_com2_n = !(chip_sel_gate & hit_com2);
wire logic rd_com2_n = !(chip_rd_gate & hit_com2);
wire logic wr_com2_n = !(chip_wr_gate & hit_com2);

wire logic cs_com3_n = !(chip_sel_gate & hit_com3);
wire logic rd_com3_n = !(chip_rd_gate & hit_com3);
wire logic wr_com3_n = !(chip_wr_gate & hit_com3);

wire logic cs_com4_n = !(chip_sel_gate & hit_com4);
wire logic rd_com4_n = !(chip_rd_gate & hit_com4);
wire logic wr_com4_n = !(chip_wr_gate & hit_com4);

wire logic cs_lpt_n = !(chip_sel_gate & hit_lpt);
wire logic rd_lpt_n = !(chip_rd_gate & hit_lpt);
wire logic wr_lpt_n = !(chip_wr_gate & hit_lpt);

wire logic cs_lpt2_n = !(chip_sel_gate & hit_lpt2);
wire logic rd_lpt2_n = !(chip_rd_gate & hit_lpt2);
wire logic wr_lpt2_n = !(chip_wr_gate & hit_lpt2);

wire logic cs_ide_n = !(chip_sel_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);
wire logic rd_ide_n = !(chip_rd_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);
wire logic wr_ide_n = !(chip_wr_gate & (pci_ide_cmd_hit | pci_ide_ctrl_hit) & pci_ide_command[0]);

wire logic cs_pci_n = !(chip_sel_gate & hit_pci);
wire logic rd_pci_n = !(chip_rd_gate & hit_pci);
wire logic wr_pci_n = !(chip_wr_gate & hit_pci);


assign chip_sel_gate = chip_io_vld;
assign chip_rd_gate  = chip_io_vld & ~chip_io_we;
assign chip_wr_gate  = chip_io_vld &  chip_io_we;


// Writes to the ISA debug console port complete as ordinary I/O.

wire logic pit_out0 = i_dev_pit_out0;   // PIT channel 0 OUT to IRQ0
logic       intr_m, intr_s;  // master/slave PIC INTR
wire logic [ 7: 0] inta_vector_m = i_dev_inta_vector_m;
wire logic [ 7: 0] inta_vector_s = i_dev_inta_vector_s;

logic [ 7: 0] ir_m;            // master PIC IRR input vector
wire logic       rtc_irq = i_dev_rtc_irq;           // aggregated RTC alarm/periodic interrupt sources
// INTA vector: slave IRQ (cascaded on IR2) takes the slave vector; all others take the master vector
wire logic pic_cascade_selected = intr_m && (inta_vector_m[2:0] == 3'd2);
assign o_pic_inta_vector = pic_cascade_selected ? inta_vector_s : inta_vector_m;
wire logic       rtc_nmi_mask = i_dev_rtc_nmi_mask;      // 0x70 bit 7 (0 = NMI enabled)
wire logic       ps2_kbd_irq = i_dev_ps2_kbd_irq;       // 8042 keyboard output buffer full
wire logic       ps2_aux_irq = i_dev_ps2_aux_irq;       // 8042 AUX OBF
wire logic [ 7: 0] pic_slave_ir_merged = {1'b0, pci_ide_legacy_irq, 1'b0, ps2_aux_irq, 1'b0, 2'b0, rtc_irq} | pci_irq_lines[15: 8]; // slave IR lines merged onto master IR2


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
    assign pci_ide_legacy_irq = !pci_ide_native && ide_irq;
    assign pci_ide_native_irq = pci_ide_native && ide_irq;
    wire logic [3: 0] pci_ide_bm_be = mux_be_act << chip_io_addr[1: 0];
    assign pci_ide_bm_wdata = mux_wdata << {chip_io_addr[1: 0], 3'b000};

    wire logic [31: 0] pci_ide_raw_cfg = i_dev_pci_ide_raw_cfg;
    wire logic [31: 0] pci_ide_io_rdata = pci_ide_bm_hit ?
                             (chip_io_addr[3] ? 32'hFFFF_FFFF :
                              pci_ide_bm_rdata >> {chip_io_addr[1: 0], 3'b000}) :
                             {16'h0000, r_ide};
    assign pci_ide_rdata = pci_ide_select && pci_cfg_addr[7: 2] == 6'h02 ?
                           {16'h0101, 7'b1000001, pci_ide_native, 8'h00} : pci_ide_raw_cfg;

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
        chipset_io_rdata = ((|(pci_elcr_hit)) === 1'b1) ? pci_elcr_rdata         :
                           ((|(hit_dma)) === 1'b1)      ? r_dma                  :
                           ((|(hit_pic_m)) === 1'b1)    ? r_pic_m                :
                           ((|(hit_pic_s)) === 1'b1)    ? r_pic_s                :
                           ((|(hit_pit)) === 1'b1)      ? r_pit                  :
                           ((|(hit_ps2)) === 1'b1)      ? r_ps2                  :
                           ((|(hit_sysport)) === 1'b1)  ? r_sysport              :
                           ((|(hit_rtc)) === 1'b1)      ? r_rtc                  :
                           ((|(hit_com)) === 1'b1)      ? r_com                  :
                           ((|(hit_com2)) === 1'b1)     ? r_com2                 :
                           ((|(hit_com3)) === 1'b1)     ? r_com3                 :
                           ((|(hit_com4)) === 1'b1)     ? r_com4                 :
                           ((|(hit_lpt)) === 1'b1)      ? r_lpt                  :
                           ((|(hit_lpt2)) === 1'b1)     ? r_lpt2                 :
                           ((|(hit_ide)) === 1'b1)      ? pci_ide_io_rdata[7: 0] :
                           ((|(hit_pci)) === 1'b1)      ? r_pci[ 7: 0]           :
                                                          8'hFF;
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

assign o_vga_mem_en_w = vram_wr_busy_r ||
                        (vram_write_access);
assign o_vga_mem_en_r = vram_read_access;
assign o_vga_mem_addr = vram_wr_busy_r ? vram_wr_addr_r :
                                         vram_offset;
assign o_vga_mem_data_w = vram_wr_busy_r                ? vram_wr_lane_data :
                          (decode_addr[ 1: 0] == 2'b01) ? mux_wdata[15: 8]  :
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
assign o_sdram_addr_off = dma_selected                  ? dma_master_addr[23:0]                  :
                          pci_dma_selected              ? pci_dma_addr[23:0]                     :
                          vga_selected                  ? LP_VRAM_BASE + {2'b00, vga_addr[21:0]} :
                          (vga_lfb_hit || vga_bank_hit) ? vga_cpu_offset                         :
                          is_ram_access                 ? decode_addr[23:0]                      :
                                                          (decode_addr[23:0] - LP_MEM_BASE_SDRAM[23:0]);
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
// PCI host bridge already aligns the selected configuration byte or word to lane zero.
    wire logic [31: 0] io_data_selected = is_io_access ?
                          (hit_pci && chip_io_vld ? r_pci :
                           (hit_ide && chip_io_vld ? pci_ide_io_rdata :
                            (P_ENABLE_PCI_VGA && is_vga_io_access && (vga_dispi_hit || i_dev_pci_vga_active ||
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

assign o_bus_ready      = !dma_selected && !pci_dma_selected && (!vga_selected || !is_main_mem_access) && bus_ready_internal;

// SDRAM busy: asserted by the controller during multi-cycle transactions
assign o_bus_busy = dma_selected | pci_dma_selected |
                    ((is_main_mem_access) && (i_sdram_busy || vga_selected));

    // Connect external device responses and controls.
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
    assign o_dev_dma_master_rdata = dma_master_rdata;
    assign o_dev_dma_master_ready = dma_master_ready;
    assign intr_m = i_dev_intr_m;
    assign intr_s = i_dev_intr_s;
    assign o_dev_ir_m = ir_m;
    assign o_dev_is_vga_io_access = is_vga_io_access;
    assign o_dev_mux_be_act = mux_be_act;
    assign o_dev_mux_valid = mux_valid;
    assign o_dev_mux_wdata = mux_wdata;
    assign o_dev_mux_we = mux_we;
    assign pci_cfg_addr = i_dev_pci_cfg_addr;
    assign o_dev_pci_cfg_rdata = pci_cfg_rdata;
    assign pci_cfg_valid = i_dev_pci_cfg_valid;
    assign pci_dma_addr = i_dev_pci_dma_addr;
    assign o_dev_pci_dma_error = pci_dma_error;
    assign o_dev_pci_dma_ready = pci_dma_ready;
    assign pci_dma_valid = i_dev_pci_dma_valid;
    assign pci_dma_wdata = i_dev_pci_dma_wdata;
    assign pci_dma_write = i_dev_pci_dma_write;
    assign o_dev_pci_elcr = pci_elcr;
    assign o_dev_pci_ide_addr = pci_ide_addr;
    assign o_dev_pci_ide_bm_be = pci_ide_bm_be;
    assign o_dev_pci_ide_bm_hit = pci_ide_bm_hit;
    assign pci_ide_bm_rdata = i_dev_pci_ide_bm_rdata;
    assign o_dev_pci_ide_bm_select = pci_ide_bm_select;
    assign o_dev_pci_ide_bm_wdata = pci_ide_bm_wdata;
    assign pci_ide_busy = i_dev_pci_ide_busy;
    assign o_dev_pci_ide_native_irq = pci_ide_native_irq;
    assign o_dev_pci_ide_select = pci_ide_select;
    assign o_dev_pic_cascade_selected = pic_cascade_selected;
    assign o_dev_pic_slave_ir_merged = pic_slave_ir_merged;
    assign r_com = i_dev_r_com;
    assign r_com2 = i_dev_r_com2;
    assign r_com3 = i_dev_r_com3;
    assign r_com4 = i_dev_r_com4;
    assign r_dma = i_dev_r_dma;
    assign r_lpt = i_dev_r_lpt;
    assign r_lpt2 = i_dev_r_lpt2;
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
    assign vga_addr = i_dev_vga_addr;
    assign vga_bank = i_dev_vga_bank;
    assign vga_cfg_rdata = i_dev_vga_cfg_rdata;
    assign o_dev_vga_cfg_select = vga_cfg_select;
    assign vga_io_rdata = i_dev_vga_io_rdata;
    assign vga_io_ready = i_dev_vga_io_ready;
    assign vga_lfb_base = i_dev_vga_lfb_base;
    assign o_dev_vga_ready = vga_ready;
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
