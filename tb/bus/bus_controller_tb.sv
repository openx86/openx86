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
//  File       : bus_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:10 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed bus address-decoding and DMA response routing test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks A20, SDRAM, BIOS aliases, I/O strobes, unmapped reads and
//  exclusive DMA ownership of a delayed SDRAM response.
// ============================================================================

`timescale 1ns/1ps

module bus_controller_tb;
    logic         clk;
    logic         rst_n;
    logic [31: 0] bus_address;
    logic [31: 0] bus_wdata;
    logic [31: 0] bus_rdata;
    logic         bus_valid;
    logic         bus_write;
    logic         bus_io;
    logic [ 3: 0] bus_be_n;
    logic         bus_ready;
    logic         bus_busy;
    logic [16: 0] bios_addr;
    logic         bios_req;
    logic         bios_we;
    logic         ext_bios_req;
    logic         sdram_ready;
    logic         sdram_busy;
    logic         sdram_en;
    logic         sdram_we;
    logic [23: 0] sdram_addr;
    logic [31: 0] sdram_wdata;
    logic [ 3: 0] sdram_be_n;
    logic         a20_enable;
    logic         com_cs_n;
    logic         com_rd_n;
    logic         com_wr_n;
    logic [31: 0] dma_addr;
    logic         dma_valid;
    logic         dma_write;
    logic         dma_ready;
    logic [ 7: 0] dma_rdata;

    bus_controller #(
        .P_ENABLE_PCI_VGA (1'b0)
    ) dut (
        .i_bus_address              (bus_address),
        .i_bus_data_write           (bus_wdata),
        .o_bus_data_read            (bus_rdata),
        .i_bus_valid                (bus_valid),
        .i_bus_write_enable         (bus_write),
        .i_bus_io_access            (bus_io),
        .i_bus_be_n                 (bus_be_n),
        .o_bus_ready                (bus_ready),
        .o_bus_busy                 (bus_busy),
        .i_bios_rdata               (32'h4433_2211),
        .i_bios_ready               (1'b1),
        .o_bios_addr                (bios_addr),
        .o_bios_req                 (bios_req),
        .o_bios_we                  (bios_we),
        .o_bios_wstrb               (),
        .o_bios_wdata               (),
        .i_ext_bios_rdata           (32'hAA55_1234),
        .i_ext_bios_ready           (1'b1),
        .o_ext_bios_addr            (),
        .o_ext_bios_req             (ext_bios_req),
        .o_ext_bios_rom             (),
        .o_ext_bios_we              (),
        .o_ext_bios_wstrb           (),
        .o_ext_bios_wdata           (),
        .i_sdram_rdata              (32'h89AB_CDEF),
        .i_sdram_ready              (sdram_ready),
        .i_sdram_busy               (sdram_busy),
        .o_sdram_en                 (sdram_en),
        .o_sdram_we                 (sdram_we),
        .o_sdram_addr_off           (sdram_addr),
        .o_sdram_wdata              (sdram_wdata),
        .o_sdram_be_n               (sdram_be_n),
        .o_vga_mem_en_w             (),
        .o_vga_mem_en_r             (),
        .o_vga_mem_addr             (),
        .o_vga_mem_data_w           (),
        .i_vga_mem_data_r           ('0),
        .o_vga_io_en_w              (),
        .o_vga_io_en_r              (),
        .o_vga_io_addr              (),
        .o_vga_io_data_w            (),
        .i_vga_io_data_r            ('0),
        .o_pic_intr                 (),
        .i_pic_inta                 ('0),
        .i_nmi_ext                  ('0),
        .o_nmi                      (),
        .o_pic_inta_vector          (),
        .o_dev_chip_io_addr         (),
        .o_dev_chip_io_vld          (),
        .o_dev_chip_io_we           (),
        .o_dev_cs_com2_n            (),
        .o_dev_cs_com3_n            (),
        .o_dev_cs_com4_n            (),
        .o_dev_cs_com_n             (com_cs_n),
        .o_dev_cs_dma_n             (),
        .o_dev_cs_ide_n             (),
        .o_dev_cs_lpt2_n            (),
        .o_dev_cs_lpt_n             (),
        .o_dev_cs_pci_n             (),
        .o_dev_cs_pic_m_n           (),
        .o_dev_cs_pic_s_n           (),
        .o_dev_cs_pit_n             (),
        .o_dev_cs_ps2_n             (),
        .o_dev_cs_rtc_n             (),
        .o_dev_cs_sysport_n         (),
        .i_dev_dma_master_addr      (dma_addr),
        .o_dev_dma_master_rdata     (dma_rdata),
        .o_dev_dma_master_ready     (dma_ready),
        .i_dev_dma_master_valid     (dma_valid),
        .i_dev_dma_master_wdata     (8'h5A),
        .i_dev_dma_master_we        (dma_write),
        .i_dev_ide_irq              ('0),
        .i_dev_inta_vector_m        ('0),
        .i_dev_inta_vector_s        ('0),
        .i_dev_intr_m               ('0),
        .i_dev_intr_s               ('0),
        .o_dev_ir_m                 (),
        .o_dev_is_vga_io_access     (),
        .o_dev_mux_be_act           (),
        .o_dev_mux_valid            (),
        .o_dev_mux_wdata            (),
        .o_dev_mux_we               (),
        .i_dev_pci_vga_active       ('0),
        .i_dev_pci_cfg_addr         ('0),
        .i_dev_pci_cfg_be           ('0),
        .o_dev_pci_cfg_rdata        (),
        .i_dev_pci_cfg_valid        ('0),
        .i_dev_pci_cfg_wdata        ('0),
        .i_dev_pci_cfg_write        ('0),
        .i_dev_pci_dma_addr         ('0),
        .i_dev_pci_dma_be           ('0),
        .o_dev_pci_dma_error        (),
        .o_dev_pci_dma_ready        (),
        .i_dev_pci_dma_valid        ('0),
        .i_dev_pci_dma_wdata        ('0),
        .i_dev_pci_dma_write        ('0),
        .o_dev_pci_elcr             (),
        .o_dev_pci_ide_addr         (),
        .i_dev_pci_ide_bars         ('0),
        .o_dev_pci_ide_bm_be        (),
        .o_dev_pci_ide_bm_hit       (),
        .i_dev_pci_ide_bm_rdata     ('0),
        .o_dev_pci_ide_bm_select    (),
        .o_dev_pci_ide_bm_wdata     (),
        .i_dev_pci_ide_busy         ('0),
        .i_dev_pci_ide_command      ('0),
        .o_dev_pci_ide_native_irq   (),
        .i_dev_pci_ide_raw_cfg      ('0),
        .o_dev_pci_ide_select       (),
        .o_dev_pic_cascade_selected (),
        .o_dev_pic_slave_ir_merged  (),
        .i_dev_pit_out0             ('0),
        .i_dev_ps2_aux_irq          ('0),
        .i_dev_ps2_kbd_irq          ('0),
        .i_dev_r_com                (8'hA5),
        .i_dev_r_com2               ('0),
        .i_dev_r_com3               ('0),
        .i_dev_r_com4               ('0),
        .i_dev_r_dma                ('0),
        .i_dev_r_ide                ('0),
        .i_dev_r_lpt                ('0),
        .i_dev_r_lpt2               ('0),
        .i_dev_r_pci                ('0),
        .i_dev_r_pic_m              ('0),
        .i_dev_r_pic_s              ('0),
        .i_dev_r_pit                ('0),
        .i_dev_r_ps2                ('0),
        .i_dev_r_rtc                ('0),
        .i_dev_r_sysport            ('0),
        .o_dev_rd_com2_n            (),
        .o_dev_rd_com3_n            (),
        .o_dev_rd_com4_n            (),
        .o_dev_rd_com_n             (com_rd_n),
        .o_dev_rd_dma_n             (),
        .o_dev_rd_ide_n             (),
        .o_dev_rd_lpt2_n            (),
        .o_dev_rd_lpt_n             (),
        .o_dev_rd_pci_n             (),
        .o_dev_rd_pic_m_n           (),
        .o_dev_rd_pic_s_n           (),
        .o_dev_rd_pit_n             (),
        .o_dev_rd_ps2_n             (),
        .o_dev_rd_rtc_n             (),
        .o_dev_rd_sysport_n         (),
        .i_dev_rtc_irq              ('0),
        .i_dev_rtc_nmi_mask         ('0),
        .i_dev_sysport_a20_en       (a20_enable),
        .i_dev_vga_addr             ('0),
        .i_dev_vga_bank             ('0),
        .i_dev_vga_be               ('0),
        .i_dev_vga_cfg_rdata        ('0),
        .o_dev_vga_cfg_select       (),
        .i_dev_vga_command          ('0),
        .i_dev_vga_io_rdata         ('0),
        .i_dev_vga_io_ready         ('0),
        .i_dev_vga_legacy_addr      ('0),
        .i_dev_vga_legacy_wdata     ('0),
        .i_dev_vga_legacy_write     ('0),
        .i_dev_vga_lfb_base         ('0),
        .o_dev_vga_ready            (),
        .i_dev_vga_rom_base         ('0),
        .i_dev_vga_rom_enable       ('0),
        .i_dev_vga_valid            ('0),
        .i_dev_vga_wdata            ('0),
        .i_dev_vga_write            ('0),
        .o_dev_wr_com2_n            (),
        .o_dev_wr_com3_n            (),
        .o_dev_wr_com4_n            (),
        .o_dev_wr_com_n             (com_wr_n),
        .o_dev_wr_dma_n             (),
        .o_dev_wr_ide_n             (),
        .o_dev_wr_lpt2_n            (),
        .o_dev_wr_lpt_n             (),
        .o_dev_wr_pci_n             (),
        .o_dev_wr_pic_m_n           (),
        .o_dev_wr_pic_s_n           (),
        .o_dev_wr_pit_n             (),
        .o_dev_wr_ps2_n             (),
        .o_dev_wr_rtc_n             (),
        .o_dev_wr_sysport_n         (),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n       = 1'b0;
        bus_address = 32'h0;
        bus_wdata   = 32'h0;
        bus_valid   = 1'b0;
        bus_write   = 1'b0;
        bus_io      = 1'b0;
        bus_be_n    = 4'h0;
        a20_enable  = 1'b1;
        sdram_busy  = 1'b0;
        sdram_ready = 1'b0;
        dma_addr    = 32'h0;
        dma_valid   = 1'b0;
        dma_write   = 1'b0;
        repeat (2) @(negedge clk);
        rst_n       = 1'b1;
        bus_valid   = 1'b1;
        bus_address = 32'h0010_0020;
        a20_enable  = 1'b0;
        #1;
        if (!sdram_en || sdram_addr !== 24'h000020 || bus_ready)
            $fatal(1, "FAIL: A20 gate or SDRAM request");
        a20_enable = 1'b1;
        #1;
        if (sdram_addr !== 24'h100020)
            $fatal(1, "FAIL: A20 enabled");
        sdram_ready = 1'b1;
        #1;
        if (!bus_ready || bus_rdata !== 32'h89AB_CDEF)
            $fatal(1, "FAIL: SDRAM completion");
        sdram_ready = 1'b0;

        bus_address = 32'hFFFF_FFF0;
        #1;
        if (!bios_req || bios_we || bios_addr !== 17'h1FFF0 ||
            !bus_ready || bus_rdata !== 32'h4433_2211)
            $fatal(1, "FAIL: reset-vector BIOS alias");
        bus_address = 32'h000C_0000;
        #1;
        if (!ext_bios_req || bios_req || !bus_ready || bus_rdata !== 32'hAA55_1234)
            $fatal(1, "FAIL: extended BIOS");
        bus_address = 32'h0800_0000;
        #1;
        if (!bus_ready || sdram_en || bus_rdata !== 32'hFFFF_FFFF)
            $fatal(1, "FAIL: unmapped memory");

        bus_io      = 1'b1;
        bus_address = 32'h3F8;
        bus_be_n    = 4'b1110;
        #1;
        if (com_cs_n || com_rd_n || !com_wr_n || !bus_ready || bus_rdata[7:0] !== 8'hA5)
            $fatal(1, "FAIL: COM1 read strobe");
        bus_write = 1'b1;
        #1;
        if (com_cs_n || !com_rd_n || com_wr_n || !bus_ready)
            $fatal(1, "FAIL: COM1 write strobe");
        bus_valid = 1'b0;
        @(negedge clk);

        // DMA must retain the SDRAM response even when the CPU requests RAM.
        bus_valid   = 1'b1;
        bus_write   = 1'b0;
        bus_io      = 1'b0;
        bus_address = 32'h40;
        dma_valid   = 1'b1;
        dma_write   = 1'b1;
        dma_addr    = 32'h41;
        #1;
        if (!sdram_en || !sdram_we || sdram_addr !== 24'h41 ||
            sdram_wdata !== 32'h0000_5A00 || sdram_be_n !== 4'b1101 || !bus_busy || bus_ready)
            $fatal(1, "FAIL: DMA byte lane or priority");
        @(negedge clk);
        sdram_busy  = 1'b1;
        #1;
        if (!sdram_en || dma_ready || bus_ready)
            $fatal(1, "FAIL: DMA backpressure");
        @(negedge clk);
        sdram_ready = 1'b1;
        #1;
        if (!dma_ready || bus_ready || dma_rdata !== 8'hCD)
            $fatal(1, "FAIL: DMA response routing");
        @(negedge clk);
        dma_valid   = 1'b0;
        sdram_ready = 1'b0;
        sdram_busy  = 1'b0;
        #1;
        if (!sdram_en || sdram_we || sdram_addr !== 24'h40)
            $fatal(1, "FAIL: CPU resumes after DMA");
        $display("bus_controller_tb PASS");
        $finish;
    end
endmodule
