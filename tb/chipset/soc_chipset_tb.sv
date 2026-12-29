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
//  File       : soc_chipset_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 13:02:32 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI IDE system bus integration test.
// ----------------------------------------------------------------------------
//  Description:
//  Programs the PCI function and transfers a sector through system RAM in
//  compatibility and native modes. A delayed SDRAM model checks descriptor
//  fetch, byte enables, data and interrupt routing.
// ============================================================================

module soc_chipset_tb;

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

    soc_chipset #(
        .P_USE_PS2_PHY       (1'b0),
        .P_RTC_CLK_HZ        (8192),
        .P_PIT_TICK_DIV      (1),
        .P_DISK_SECTOR_COUNT (4),
        .P_ENABLE_PCI_VGA    (1'b1)
    ) dut (
        .i_bus_address                     (bus_addr),
        .i_bus_data_write                  (bus_wdata),
        .o_bus_data_read                   (bus_rdata),
        .i_bus_valid                       (bus_valid),
        .i_bus_write_enable                (bus_we),
        .i_bus_io_access                   (bus_io),
        .i_bus_be_n                        (bus_be_n),
        .o_bus_ready                       (bus_ready),
        .o_bus_busy                        (),
        .i_bios_rdata                      (32'h0),
        .i_bios_ready                      (1'b1),
        .o_bios_addr                       (),
        .o_bios_req                        (),
        .o_bios_we                         (sys_bios_we),
        .o_bios_wstrb                      (),
        .o_bios_wdata                      (),
        .i_ext_bios_rdata                  (32'hAA55_1234),
        .i_ext_bios_ready                  (1'b1),
        .o_ext_bios_addr                   (ext_bios_addr),
        .o_ext_bios_req                    (),
        .o_ext_bios_rom                    (),
        .o_ext_bios_we                     (ext_bios_we),
        .o_ext_bios_wstrb                  (ext_bios_wstrb),
        .o_ext_bios_wdata                  (ext_bios_wdata),
        .i_sdram_rdata                     (mem_rdata),
        .i_sdram_ready                     (mem_ready),
        .i_sdram_busy                      (mem_busy),
        .o_sdram_en                        (mem_en),
        .o_sdram_we                        (mem_we),
        .o_sdram_addr_off                  (mem_addr),
        .o_sdram_wdata                     (mem_wdata),
        .o_sdram_be_n                      (mem_be_n),
        .o_vga_mem_en_w                    (),
        .o_vga_mem_en_r                    (),
        .o_vga_mem_addr                    (),
        .o_vga_mem_data_w                  (),
        .i_vga_mem_data_r                  (8'h0),
        .o_vga_io_en_w                     (),
        .o_vga_io_en_r                     (),
        .o_vga_io_addr                     (),
        .o_vga_io_data_w                   (),
        .i_vga_io_data_r                   (8'h0),
        .o_pci_vga_active                  (),
        .o_soc_chipset_phy_pci_vga_rgb     (),
        .o_soc_chipset_phy_pci_vga_hsync   (),
        .o_soc_chipset_phy_pci_vga_vsync   (),
        .o_soc_chipset_phy_ps2_kbd_clk_out (),
        .o_soc_chipset_phy_ps2_kbd_clk_oe  (),
        .i_soc_chipset_phy_ps2_kbd_clk_in  (1'b1),
        .o_soc_chipset_phy_ps2_kbd_dat_out (),
        .o_soc_chipset_phy_ps2_kbd_dat_oe  (),
        .i_soc_chipset_phy_ps2_kbd_dat_in  (1'b1),
        .o_soc_chipset_phy_ps2_aux_clk_out (),
        .o_soc_chipset_phy_ps2_aux_clk_oe  (),
        .i_soc_chipset_phy_ps2_aux_clk_in  (1'b1),
        .o_soc_chipset_phy_ps2_aux_dat_out (),
        .o_soc_chipset_phy_ps2_aux_dat_oe  (),
        .i_soc_chipset_phy_ps2_aux_dat_in  (1'b1),
        .o_soc_chipset_phy_clk             (),
        .o_soc_chipset_phy_cmd_o           (),
        .o_soc_chipset_phy_cmd_oe          (),
        .i_soc_chipset_phy_cmd_i           (1'b1),
        .o_soc_chipset_phy_dat_o           (),
        .o_soc_chipset_phy_dat_oe          (),
        .i_soc_chipset_phy_dat_i           (4'hF),
        .o_pic_intr                        (intr),
        .i_pic_inta                        (inta),
        .i_nmi_ext                         (1'b0),
        .o_nmi                             (),
        .o_speaker                         (),
        .o_fast_reset                      (),
        .o_pic_inta_vector                 (vector),
        .clk                               (clk),
        .rst_n                             (rst_n)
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
                   dut.u_bus_controller.pci_ide_bars[159:128], dut.u_pci_ide_dma.error_status, dut.dev_ata_dma_fault);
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
        $display("PASS soc_chipset_tb");
        $finish;
    end
    initial begin
        repeat (50000) @(posedge clk);
        $fatal(1, "FAIL PCI IDE timeout stage=%0d cmd=%h native=%b ata=%0d status=%h dma=%0d start=%b req=%b mem=%b addr=%h irq=%b",
               test_stage, dut.u_bus_controller.pci_ide_command, dut.u_bus_controller.pci_ide_native, dut.u_ide.u_ata.ata_state,
               dut.u_ide.u_ata.status_r, dut.u_pci_ide_dma.dma_state, dut.u_pci_ide_dma.start_bit,
               dut.dev_ata_dma_request, dut.u_bus_controller.pci_dma_valid, dut.u_bus_controller.pci_dma_addr, dut.u_bus_controller.ide_irq);
    end
endmodule
