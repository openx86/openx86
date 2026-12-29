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
//  File       : pci_ide_system_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI IDE system bus integration test.
// ----------------------------------------------------------------------------
//  Description:
//  Programs the PCI function and transfers a sector through system RAM in
//  compatibility and native modes. A delayed SDRAM model checks descriptor
//  fetch, byte enables, data and interrupt routing.
// ============================================================================


module pci_ide_system_tb;

    logic clk, rst_n, bus_valid, bus_we, bus_ready, intr, inta;
    logic bus_io, ext_bios_we, sys_bios_we;
    logic [3: 0] bus_be_n, ext_bios_wstrb;
    logic [16: 0] ext_bios_addr;
    logic [31: 0] ext_bios_wdata;
    logic [31: 0] bus_addr, bus_wdata, bus_rdata;
    logic [ 7: 0] vector;
    logic mem_en, mem_we, mem_ready, mem_busy;
    logic [23: 0] mem_addr;
    logic [31: 0] mem_wdata, mem_rdata;
    logic [ 3: 0] mem_be_n;
    logic [31: 0] memory [0:8191];
    logic [31: 0] vram_word, value;

    pci_ide_bus_harness #(
        .P_DISK_SECTOR_COUNT (4),
        .P_ENABLE_PCI_VGA (1'b1)
    ) dut (
        .i_bus_address      (bus_addr),
        .i_bus_data_write   (bus_wdata),
        .o_bus_data_read    (bus_rdata),
        .i_bus_valid        (bus_valid),
        .i_bus_write_enable (bus_we),
        .i_bus_io_access    (bus_io),
        .i_bus_be_n         (bus_be_n),
        .o_bus_ready        (bus_ready),
        .o_bus_busy         (),
        .i_bios_rdata       (32'h0),
        .i_bios_ready       (1'b1),
        .o_bios_addr        (),
        .o_bios_req         (),
        .o_bios_we          (sys_bios_we),
        .o_bios_wstrb       (),
        .o_bios_wdata       (),
        .i_ext_bios_rdata   (32'hAA55_1234),
        .i_ext_bios_ready   (1'b1),
        .o_ext_bios_addr    (ext_bios_addr),
        .o_ext_bios_req     (),
        .o_ext_bios_rom (),
        .o_ext_bios_we      (ext_bios_we),
        .o_ext_bios_wstrb   (ext_bios_wstrb),
        .o_ext_bios_wdata   (ext_bios_wdata),
        .i_sdram_rdata      (mem_rdata),
        .i_sdram_ready      (mem_ready),
        .i_sdram_busy       (mem_busy),
        .o_sdram_en         (mem_en),
        .o_sdram_we         (mem_we),
        .o_sdram_addr_off   (mem_addr),
        .o_sdram_wdata      (mem_wdata),
        .o_sdram_be_n       (mem_be_n),
        .o_vga_mem_en_w     (),
        .o_vga_mem_en_r     (),
        .o_vga_mem_addr     (),
        .o_vga_mem_data_w   (),
        .i_vga_mem_data_r   (8'h0),
        .o_vga_io_en_w      (),
        .o_vga_io_en_r      (),
        .o_vga_io_addr      (),
        .o_vga_io_data_w    (),
        .i_vga_io_data_r    (8'h0),
        .o_pci_vga_active   (),
        .o_pci_vga_rgb      (),
        .o_pci_vga_hsync    (),
        .o_pci_vga_vsync    (),
        .o_ps2_kbd_clk_out  (),
        .o_ps2_kbd_clk_oe   (),
        .i_ps2_kbd_clk_in   (1'b1),
        .o_ps2_kbd_dat_out  (),
        .o_ps2_kbd_dat_oe   (),
        .i_ps2_kbd_dat_in   (1'b1),
        .o_ps2_aux_clk_out  (),
        .o_ps2_aux_clk_oe   (),
        .i_ps2_aux_clk_in   (1'b1),
        .o_ps2_aux_dat_out  (),
        .o_ps2_aux_dat_oe   (),
        .i_ps2_aux_dat_in   (1'b1),
        .o_sdio_clk         (),
        .o_sdio_cmd_o       (),
        .o_sdio_cmd_oe      (),
        .i_sdio_cmd_i       (1'b1),
        .o_sdio_dat_o       (),
        .o_sdio_dat_oe      (),
        .i_sdio_dat_i       (4'hF),
        .o_pic_intr         (intr),
        .i_pic_inta         (inta),
        .i_nmi_ext          (1'b0),
        .o_nmi              (),
        .o_speaker          (),
        .o_fast_reset       (),
        .o_pic_inta_vector  (vector),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    always #5 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n) begin
            mem_busy       <= 1'b0;
            mem_ready      <= 1'b0;
            mem_rdata      <= 32'h0;
        end else begin
            mem_busy  <= 1'b0;
            mem_ready <= mem_busy;
            if (mem_en && !mem_busy && !mem_ready) begin
                mem_busy  <= 1'b1;
                mem_rdata <= mem_addr >= 24'hC00000 ? vram_word : memory[mem_addr[14:2]];
                if (mem_we)
                    for (int i = 0; i < 4; i++)
                        if (!mem_be_n[i]) begin
                            if (mem_addr >= 24'hC00000) vram_word[8*i +: 8] <= mem_wdata[8*i +: 8];
                            else memory[mem_addr[14:2]][8*i +: 8] <= mem_wdata[8*i +: 8];
                        end
            end
        end
    end


    task automatic io_write(input logic [15: 0] addr, input logic [31: 0] data, input logic [3: 0] be_n);
        @(negedge clk);
        bus_addr = {16'h0000, addr};
        bus_wdata = data;
        bus_be_n = be_n;
        bus_io = 1'b1;
        bus_we = 1'b1;
        bus_valid = 1'b1;
        do @(posedge clk); while (!bus_ready);
        @(negedge clk);
        bus_valid = 1'b0;
    endtask

    task automatic io_read(input logic [15: 0] addr, input logic [3: 0] be_n, output logic [31: 0] data);
        @(negedge clk);
        bus_addr = {16'h0000, addr};
        bus_be_n = be_n;
        bus_io = 1'b1;
        bus_we = 1'b0;
        bus_valid = 1'b1;
        do @(posedge clk); while (!bus_ready);
        data = bus_rdata;
        @(negedge clk);
        bus_valid = 1'b0;
    endtask

    task automatic mem_access(input logic [31:0] addr, input bit write, input logic [31:0] data);
        @(negedge clk);
        bus_addr = addr;
        bus_wdata = data;
        bus_be_n = 4'h0;
        bus_io = 1'b0;
        bus_we = write;
        bus_valid = 1'b1;
        do @(posedge clk); while (!bus_ready);
        value = bus_rdata;
        @(negedge clk);
        bus_valid = 1'b0;
    endtask

    task automatic out8(input logic [15: 0] addr, input logic [7: 0] data);
        io_write(addr, {24'h0, data}, 4'b1110);
    endtask
    task automatic select_lba(input logic [15: 0] base);
        out8(base + 16'd2, 8'h01);
        out8(base + 16'd3, 8'h01);
        out8(base + 16'd4, 8'h00);
        out8(base + 16'd5, 8'h00);
        out8(base + 16'd6, 8'hE0);
    endtask

    int test_stage;
    initial begin
        clk = 0;
        rst_n = 0;
        bus_valid = 0;
        bus_we = 0;
        bus_io = 0;
        bus_addr = 0;
        bus_wdata = 0;
        bus_be_n = 4'hF;
        inta = 0;
        for (int i = 0; i < 8192; i++) memory[i] = 0;
        for (int i = 0; i < 512; i++)
            dut.u_ide.u_disk.g_bram_only.image[512+i] = 8'(i ^ 8'hA5);
        memory[32'h1000 >> 2] = 32'h0000_2000;
        memory[32'h1004 >> 2] = 32'h8000_0200;
        repeat (4) @(negedge clk);
        rst_n = 1;
        io_read(16'h04D1, 4'b1110, value);
        if (value[7: 0] !== 8'h08) $fatal(1, "FAIL ELCR reset %h", value);
        out8(16'h04D1, 8'hFF);
        io_read(16'h04D1, 4'b1110, value);
        if (value[7: 0] !== 8'hDE) $fatal(1, "FAIL ELCR mask %h", value);
        out8(16'h04D1, 8'h08);
        io_write(16'h0CF8, 32'h8000_183C, 4'b0000);
        io_read(16'h0CFC, 4'b0000, value);
        if (value[15: 0] !== 16'h010B) $fatal(1, "FAIL IDE interrupt line %h", value);
        io_write(16'h0CF8, 32'h8000_1800, 4'b0000);
        io_read(16'h0CFC, 4'b0000, value);
        if (value !== 32'h86D1_1234) $fatal(1, "FAIL IDE PCI ID %h", value);
        io_write(16'h0CF8, 32'h8000_1820, 4'b0000);
        io_write(16'h0CFC, 32'h0000_C100, 4'b0000);
        io_write(16'h0CF8, 32'h8000_1804, 4'b0000);
        out8(16'h0CFC, 8'h05);
        if (dut.u_bus_controller.pci_ide_bars[159:128] !== 32'h0000_C100)
            $fatal(1, "FAIL IDE BAR4 %h", dut.u_bus_controller.pci_ide_bars[159:128]);
        io_write(16'hC104, 32'h0000_1000, 4'b0000);
        if (dut.u_pci_ide_dma.prdt !== 32'h0000_1000)
            $fatal(1, "FAIL PRDT register %h", dut.u_pci_ide_dma.prdt);
        select_lba(16'h01F0);
        out8(16'h01F7, 8'hC8);
        out8(16'hC100, 8'h09);
        if (!dut.u_pci_ide_dma.start_bit)
            $fatal(1, "FAIL BM start hit=%b bar=%h status=%b fault=%b", dut.u_bus_controller.pci_ide_bm_hit,
                   dut.u_bus_controller.pci_ide_bars[159:128], dut.u_pci_ide_dma.error_status, dut.u_bus_controller.ata_dma_fault);
        test_stage = 1;
        wait (dut.u_bus_controller.ide_irq);
        test_stage = 2;
        for (int i = 0; i < 512; i++)
            if (memory[(32'h2000+i)>>2][8*((32'h2000+i)%4) +: 8] !== 8'(i ^ 8'hA5))
                $fatal(1, "FAIL PCI DMA read byte %0d", i);
        io_read(16'hC102, 4'b1110, value);
        if (!value[2]) $fatal(1, "FAIL PCI DMA interrupt status %h internal=%h irq=%b irq_d=%b", value, dut.u_pci_ide_dma.o_reg_rdata, dut.u_bus_controller.ide_irq, dut.u_pci_ide_dma.irq_d);
        io_read(16'h01F7, 4'b1110, value);
        out8(16'hC102, 8'h06);
        io_write(16'h0CF8, 32'h8000_1810, 4'b0000);
        io_write(16'h0CFC, 32'h0000_C200, 4'b0000);
        io_write(16'h0CF8, 32'h8000_1814, 4'b0000);
        io_write(16'h0CFC, 32'h0000_C204, 4'b0000);
        io_write(16'h0CF8, 32'h8000_1808, 4'b0000);
        out8(16'h0CFD, 8'h83);
        io_read(16'h0CFC, 4'b0000, value);
        if (value[15: 8] !== 8'h83) $fatal(1, "FAIL native mode %h", value);
        for (int i = 0; i < 128; i++) memory[(32'h2000 >> 2)+i] = 32'h7654_3210 ^ 32'(i);
        select_lba(16'hC200);
        out8(16'hC207, 8'hCA);
        out8(16'hC100, 8'h01);
        test_stage = 3;
        wait (dut.u_bus_controller.pci_ide_native_irq);
        test_stage = 4;
        if (!dut.u_bus_controller.pic_slave_ir_merged[3] || dut.u_bus_controller.pic_slave_ir_merged[6])
            $fatal(1, "FAIL native IRQ routing");
        for (int i = 0; i < 128; i++)
            if ({dut.u_ide.u_disk.g_bram_only.image[512+4*i+3],
                 dut.u_ide.u_disk.g_bram_only.image[512+4*i+2],
                 dut.u_ide.u_disk.g_bram_only.image[512+4*i+1],
                 dut.u_ide.u_disk.g_bram_only.image[512+4*i]} !== (32'h7654_3210 ^ 32'(i)))
                $fatal(1, "FAIL PCI DMA write dword %0d", i);
        io_read(16'hC207, 4'b1110, value);
        if (dut.u_bus_controller.pci_ide_native_irq) $fatal(1, "FAIL native IRQ acknowledge");
        io_write(16'h0CF8, 32'h8000_1000, 4'h0);
        io_read(16'h0CFC, 4'h0, value);
        if (value !== 32'h1111_1234) $fatal(1, "FAIL VGA PCI ID %h", value);
        io_read(16'h0CFD, 4'hE, value);
        if (value[7:0] !== 8'h12) $fatal(1, "FAIL VGA PCI vendor byte %h", value);
        io_read(16'h0CFE, 4'hC, value);
        if (value[15:0] !== 16'h1111) $fatal(1, "FAIL VGA PCI device word %h", value);
        io_write(16'h0CF8, 32'h8000_1010, 4'h0);
        io_write(16'h0CFC, 32'hE000_0000, 4'h0);
        mem_access(32'hE000_0000, 1'b1, 32'h1234_5678);
        mem_access(32'hE000_0000, 1'b0, 32'h0);
        if (value !== 32'h1234_5678) $fatal(1, "FAIL VGA LFB %h", value);
        io_write(16'h0CF8, 32'h8000_1030, 4'h0);
        io_write(16'h0CFC, 32'hFFFF_FFFE, 4'h0);
        io_read(16'h0CFC, 4'h0, value);
        if (value !== 32'hFFFF_0000) $fatal(1, "FAIL VGA ROM size %h", value);
        io_write(16'h0CFC, 32'hE100_0001, 4'h0);
        mem_access(32'hE100_0000, 1'b0, 32'h0);
        if (value !== 32'hAA55_1234) $fatal(1, "FAIL VGA ROM mapping %h", value);
        io_write(16'h0CFC, 32'hE100_0000, 4'h0);
        mem_access(32'hE100_0000, 1'b0, 32'h0);
        if (value !== 32'hFFFF_FFFF) $fatal(1, "FAIL VGA ROM disable %h", value);
        io_write(16'h01CE, 32'h0, 4'hC);
        io_read(16'h01CF, 4'hC, value);
        if (value[15:4] !== 12'hB0C) $fatal(1, "FAIL VGA DISPI ID %h", value);
        io_write(16'h01CE, 32'h4, 4'hC);
        io_write(16'h01CF, 32'h81, 4'hC);
        mem_access(32'h000A_0000, 1'b0, 32'h0);
        if (value !== 32'h1234_5678) $fatal(1, "FAIL VGA banked framebuffer %h", value);
        mem_access(32'h00C0_0000, 1'b0, 32'h0);
        if (value !== 32'hFFFF_FFFF) $fatal(1, "FAIL VRAM reservation %h", value);
        io_write(16'h0CF8, 32'h8000_1004, 4'h0);
        io_write(16'h0CFC, 32'h0, 4'hC);
        mem_access(32'hE000_0000, 1'b0, 32'h0);
        if (value !== 32'hFFFF_FFFF) $fatal(1, "FAIL VGA disabled LFB %h", value);
        mem_access(32'h000A_0000, 1'b0, 32'h0);
        if (value !== 32'hFFFF_FFFF) $fatal(1, "FAIL VGA disabled legacy memory %h", value);
        io_read(16'h01CF, 4'hC, value);
        if (value !== 32'hFFFF_FFFF) $fatal(1, "FAIL VGA disabled I/O %h", value);
        $display("PASS pci_ide_system_tb");
        $finish;
    end
    initial begin
        repeat (50000) @(posedge clk);
        $fatal(1, "FAIL PCI IDE timeout stage=%0d cmd=%h native=%b ata=%0d status=%h dma=%0d start=%b req=%b mem=%b addr=%h irq=%b",
               test_stage, dut.u_bus_controller.pci_ide_command, dut.u_bus_controller.pci_ide_native, dut.u_ide.u_ata.ata_state,
               dut.u_ide.u_ata.status_r, dut.u_pci_ide_dma.dma_state, dut.u_pci_ide_dma.start_bit,
               dut.u_bus_controller.ata_dma_request, dut.u_bus_controller.pci_dma_valid, dut.u_bus_controller.pci_dma_addr, dut.u_bus_controller.ide_irq);
    end
endmodule

// Test fixture for the bus controller and its external devices.
module pci_ide_bus_harness #(
    // =========================
    // Parameters
    // =========================
    parameter logic       USE_REAL_PS2 = 1'b0,
    parameter int         PS2_CLK_HZ   = 100_000,
    parameter logic       USE_SDIO_DISK     = 1'b0,
    parameter int         P_DISK_SECTOR_COUNT = 2880,
    parameter int         P_PIT_TICK_DIV = 1,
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
    input logic clk,
    input logic rst_n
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
        .P_ENABLE_PCI_VGA (P_ENABLE_PCI_VGA)
    ) u_bus_controller (

        .i_dev_ata_dma_bytes (dev_ata_dma_bytes),
        .i_dev_ata_dma_disk_ready (dev_ata_dma_disk_ready),
        .i_dev_ata_dma_disk_valid (dev_ata_dma_disk_valid),
        .i_dev_ata_dma_disk_word (dev_ata_dma_disk_word),
        .i_dev_ata_dma_error (dev_ata_dma_error),
        .i_dev_ata_dma_fault (dev_ata_dma_fault),
        .i_dev_ata_dma_memory_ready (dev_ata_dma_memory_ready),
        .i_dev_ata_dma_memory_valid (dev_ata_dma_memory_valid),
        .i_dev_ata_dma_memory_word (dev_ata_dma_memory_word),
        .i_dev_ata_dma_request (dev_ata_dma_request),
        .i_dev_ata_dma_to_memory (dev_ata_dma_to_memory),
        .o_dev_chip_io_addr (dev_chip_io_addr),
        .o_dev_chip_io_vld (dev_chip_io_vld),
        .o_dev_chip_io_we (dev_chip_io_we),
        .o_dev_cs_com2_n (dev_cs_com2_n),
        .o_dev_cs_com3_n (dev_cs_com3_n),
        .o_dev_cs_com4_n (dev_cs_com4_n),
        .o_dev_cs_com_n (dev_cs_com_n),
        .o_dev_cs_dma_n (dev_cs_dma_n),
        .o_dev_cs_ide_n (dev_cs_ide_n),
        .o_dev_cs_lpt2_n (dev_cs_lpt2_n),
        .o_dev_cs_lpt_n (dev_cs_lpt_n),
        .o_dev_cs_pci_n (dev_cs_pci_n),
        .o_dev_cs_pic_m_n (dev_cs_pic_m_n),
        .o_dev_cs_pic_s_n (dev_cs_pic_s_n),
        .o_dev_cs_pit_n (dev_cs_pit_n),
        .o_dev_cs_ps2_n (dev_cs_ps2_n),
        .o_dev_cs_rtc_n (dev_cs_rtc_n),
        .o_dev_cs_sysport_n (dev_cs_sysport_n),
        .i_dev_dma_master_addr (dev_dma_master_addr),
        .o_dev_dma_master_rdata (dev_dma_master_rdata),
        .o_dev_dma_master_ready (dev_dma_master_ready),
        .i_dev_dma_master_valid (dev_dma_master_valid),
        .i_dev_dma_master_wdata (dev_dma_master_wdata),
        .i_dev_dma_master_we (dev_dma_master_we),
        .o_dev_i_bus_be_n (dev_i_bus_be_n),
        .o_dev_i_bus_data_write (dev_i_bus_data_write),
        .o_dev_i_pic_inta (dev_i_pic_inta),
        .o_dev_i_ps2_aux_clk_in (dev_i_ps2_aux_clk_in),
        .o_dev_i_ps2_aux_dat_in (dev_i_ps2_aux_dat_in),
        .o_dev_i_ps2_kbd_clk_in (dev_i_ps2_kbd_clk_in),
        .o_dev_i_ps2_kbd_dat_in (dev_i_ps2_kbd_dat_in),
        .o_dev_i_sdio_cmd_i (dev_i_sdio_cmd_i),
        .o_dev_i_sdio_dat_i (dev_i_sdio_dat_i),
        .o_dev_i_sdram_rdata (dev_i_sdram_rdata),
        .i_dev_ide_irq (dev_ide_irq),
        .i_dev_inta_vector_m (dev_inta_vector_m),
        .i_dev_inta_vector_s (dev_inta_vector_s),
        .i_dev_intr_m (dev_intr_m),
        .i_dev_intr_s (dev_intr_s),
        .o_dev_ir_m (dev_ir_m),
        .o_dev_is_vga_io_access (dev_is_vga_io_access),
        .o_dev_mux_be_act (dev_mux_be_act),
        .o_dev_mux_valid (dev_mux_valid),
        .o_dev_mux_wdata (dev_mux_wdata),
        .o_dev_mux_we (dev_mux_we),
        .i_dev_o_fast_reset (dev_o_fast_reset),
        .i_dev_o_pci_vga_active (dev_o_pci_vga_active),
        .i_dev_o_pci_vga_hsync (dev_o_pci_vga_hsync),
        .i_dev_o_pci_vga_rgb (dev_o_pci_vga_rgb),
        .i_dev_o_pci_vga_vsync (dev_o_pci_vga_vsync),
        .i_dev_o_ps2_aux_clk_oe (dev_o_ps2_aux_clk_oe),
        .i_dev_o_ps2_aux_clk_out (dev_o_ps2_aux_clk_out),
        .i_dev_o_ps2_aux_dat_oe (dev_o_ps2_aux_dat_oe),
        .i_dev_o_ps2_aux_dat_out (dev_o_ps2_aux_dat_out),
        .i_dev_o_ps2_kbd_clk_oe (dev_o_ps2_kbd_clk_oe),
        .i_dev_o_ps2_kbd_clk_out (dev_o_ps2_kbd_clk_out),
        .i_dev_o_ps2_kbd_dat_oe (dev_o_ps2_kbd_dat_oe),
        .i_dev_o_ps2_kbd_dat_out (dev_o_ps2_kbd_dat_out),
        .i_dev_o_sdio_clk (dev_o_sdio_clk),
        .i_dev_o_sdio_cmd_o (dev_o_sdio_cmd_o),
        .i_dev_o_sdio_cmd_oe (dev_o_sdio_cmd_oe),
        .i_dev_o_sdio_dat_o (dev_o_sdio_dat_o),
        .i_dev_o_sdio_dat_oe (dev_o_sdio_dat_oe),
        .i_dev_o_speaker (dev_o_speaker),
        .i_dev_pci_cfg_addr (dev_pci_cfg_addr),
        .i_dev_pci_cfg_be (dev_pci_cfg_be),
        .o_dev_pci_cfg_rdata (dev_pci_cfg_rdata),
        .i_dev_pci_cfg_valid (dev_pci_cfg_valid),
        .i_dev_pci_cfg_wdata (dev_pci_cfg_wdata),
        .i_dev_pci_cfg_write (dev_pci_cfg_write),
        .i_dev_pci_dma_addr (dev_pci_dma_addr),
        .i_dev_pci_dma_be (dev_pci_dma_be),
        .o_dev_pci_dma_error (dev_pci_dma_error),
        .o_dev_pci_dma_ready (dev_pci_dma_ready),
        .i_dev_pci_dma_valid (dev_pci_dma_valid),
        .i_dev_pci_dma_wdata (dev_pci_dma_wdata),
        .i_dev_pci_dma_write (dev_pci_dma_write),
        .o_dev_pci_elcr (dev_pci_elcr),
        .o_dev_pci_ide_addr (dev_pci_ide_addr),
        .i_dev_pci_ide_bars (dev_pci_ide_bars),
        .o_dev_pci_ide_bm_be (dev_pci_ide_bm_be),
        .o_dev_pci_ide_bm_hit (dev_pci_ide_bm_hit),
        .i_dev_pci_ide_bm_rdata (dev_pci_ide_bm_rdata),
        .o_dev_pci_ide_bm_select (dev_pci_ide_bm_select),
        .o_dev_pci_ide_bm_wdata (dev_pci_ide_bm_wdata),
        .i_dev_pci_ide_busy (dev_pci_ide_busy),
        .i_dev_pci_ide_command (dev_pci_ide_command),
        .o_dev_pci_ide_native_irq (dev_pci_ide_native_irq),
        .i_dev_pci_ide_raw_cfg (dev_pci_ide_raw_cfg),
        .o_dev_pci_ide_select (dev_pci_ide_select),
        .o_dev_pic_cascade_selected (dev_pic_cascade_selected),
        .o_dev_pic_slave_ir_merged (dev_pic_slave_ir_merged),
        .i_dev_pit_out0 (dev_pit_out0),
        .i_dev_pit_out1_unused (dev_pit_out1_unused),
        .i_dev_pit_out2 (dev_pit_out2),
        .i_dev_ps2_aux_irq (dev_ps2_aux_irq),
        .i_dev_ps2_kbd_irq (dev_ps2_kbd_irq),
        .i_dev_r_com (dev_r_com),
        .i_dev_r_com2 (dev_r_com2),
        .i_dev_r_com3 (dev_r_com3),
        .i_dev_r_com4 (dev_r_com4),
        .i_dev_r_dma (dev_r_dma),
        .i_dev_r_ide (dev_r_ide),
        .i_dev_r_lpt (dev_r_lpt),
        .i_dev_r_lpt2 (dev_r_lpt2),
        .i_dev_r_pci (dev_r_pci),
        .i_dev_r_pic_m (dev_r_pic_m),
        .i_dev_r_pic_s (dev_r_pic_s),
        .i_dev_r_pit (dev_r_pit),
        .i_dev_r_ps2 (dev_r_ps2),
        .i_dev_r_rtc (dev_r_rtc),
        .i_dev_r_sysport (dev_r_sysport),
        .o_dev_rd_com2_n (dev_rd_com2_n),
        .o_dev_rd_com3_n (dev_rd_com3_n),
        .o_dev_rd_com4_n (dev_rd_com4_n),
        .o_dev_rd_com_n (dev_rd_com_n),
        .o_dev_rd_dma_n (dev_rd_dma_n),
        .o_dev_rd_ide_n (dev_rd_ide_n),
        .o_dev_rd_lpt2_n (dev_rd_lpt2_n),
        .o_dev_rd_lpt_n (dev_rd_lpt_n),
        .o_dev_rd_pci_n (dev_rd_pci_n),
        .o_dev_rd_pic_m_n (dev_rd_pic_m_n),
        .o_dev_rd_pic_s_n (dev_rd_pic_s_n),
        .o_dev_rd_pit_n (dev_rd_pit_n),
        .o_dev_rd_ps2_n (dev_rd_ps2_n),
        .o_dev_rd_rtc_n (dev_rd_rtc_n),
        .o_dev_rd_sysport_n (dev_rd_sysport_n),
        .i_dev_rtc_irq (dev_rtc_irq),
        .i_dev_rtc_nmi_mask (dev_rtc_nmi_mask),
        .i_dev_sysport_a20_en (dev_sysport_a20_en),
        .i_dev_vga_addr (dev_vga_addr),
        .i_dev_vga_bank (dev_vga_bank),
        .i_dev_vga_be (dev_vga_be),
        .i_dev_vga_cfg_rdata (dev_vga_cfg_rdata),
        .o_dev_vga_cfg_select (dev_vga_cfg_select),
        .i_dev_vga_command (dev_vga_command),
        .i_dev_vga_io_rdata (dev_vga_io_rdata),
        .i_dev_vga_io_ready (dev_vga_io_ready),
        .i_dev_vga_legacy_addr (dev_vga_legacy_addr),
        .i_dev_vga_legacy_wdata (dev_vga_legacy_wdata),
        .i_dev_vga_legacy_write (dev_vga_legacy_write),
        .i_dev_vga_lfb_base (dev_vga_lfb_base),
        .o_dev_vga_ready (dev_vga_ready),
        .i_dev_vga_rom_base (dev_vga_rom_base),
        .i_dev_vga_rom_enable (dev_vga_rom_enable),
        .i_dev_vga_valid (dev_vga_valid),
        .i_dev_vga_wdata (dev_vga_wdata),
        .i_dev_vga_write (dev_vga_write),
        .o_dev_wr_com2_n (dev_wr_com2_n),
        .o_dev_wr_com3_n (dev_wr_com3_n),
        .o_dev_wr_com4_n (dev_wr_com4_n),
        .o_dev_wr_com_n (dev_wr_com_n),
        .o_dev_wr_dma_n (dev_wr_dma_n),
        .o_dev_wr_ide_n (dev_wr_ide_n),
        .o_dev_wr_lpt2_n (dev_wr_lpt2_n),
        .o_dev_wr_lpt_n (dev_wr_lpt_n),
        .o_dev_wr_pci_n (dev_wr_pci_n),
        .o_dev_wr_pic_m_n (dev_wr_pic_m_n),
        .o_dev_wr_pic_s_n (dev_wr_pic_s_n),
        .o_dev_wr_pit_n (dev_wr_pit_n),
        .o_dev_wr_ps2_n (dev_wr_ps2_n),
        .o_dev_wr_rtc_n (dev_wr_rtc_n),
        .o_dev_wr_sysport_n (dev_wr_sysport_n),
        .*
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
    .P_USE_REAL_PS2 (USE_REAL_PS2),
    .P_CLK_HZ       (PS2_CLK_HZ)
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
    .P_EXT_MEMORY_KB (P_ENABLE_PCI_VGA ? 16'd11264 : 16'd0)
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
    .P_USE_SDIO_DISK (USE_SDIO_DISK),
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
        .P_COMMAND_RESET (3'b001),
        .P_VENDOR_ID     (16'h1234),
        .P_DEVICE_ID     (16'h86D1),
        .P_CLASS_CODE    (24'h010182),
        .P_INTERRUPT_PIN (8'd1),
        .P_INTERRUPT_LINE_RESET (8'd11),
        .P_BAR_MASKS     ({32'h0, 32'hFFFF_FFF0, 32'h0, 32'h0, 32'hFFFF_FFFC, 32'hFFFF_FFF8}),
        .P_BAR_IO        (6'b010011)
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
