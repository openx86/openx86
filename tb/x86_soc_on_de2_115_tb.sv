// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : x86_soc_on_de2_115_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Board CPU, SDRAM, PS/2 and SD card integration checks
// ----------------------------------------------------------------------------
//  Module Overview:
//  Board-level integration testbench for the DE2-115 SoC top covering CPU
//  boot, SDRAM, SRAM, EEPROM, PS/2, flash and SD card paths.
// ============================================================================

`include "fpga/boards/de2_115/x86_soc_on_de2_115.v"
`include "devices_model/sdram/is42s16320b_model.svh"
`include "devices_model/eeprom/eeprom_24lc32_model.svh"
`include "devices_model/ps2/ps2_keyboard_model.svh"
`include "devices_model/ps2/ps2_mouse_model.svh"
`include "devices_model/flash/parallel_nor_flash_model.svh"
`include "devices_model/sram/is61wv102416_model.svh"
`include "devices_model/sdcard/sd_card_model.svh"
module x86_soc_on_de2_115_tb;

    logic clk, rst_n, vga_clk, vga_blank_n, vga_sync_n;
    logic [ 3: 0] dram_dqm;
    logic [12: 0] dram_addr;
    logic [ 1: 0] dram_ba, dram_data_oe;
    logic [15: 0] dram_data_out;
    logic [31: 0] dram_dq;
    logic dram_clk, dram_cke, dram_cs_n, dram_ras_n, dram_cas_n, dram_we_n;
    logic sram_ce_n;
    logic eep_scl, eep_sda, eep_sda_low, eep_busy;
    logic ps2_clk, ps2_data, keyboard_clk_low, keyboard_data_low;
    logic keyboard_send_valid, keyboard_send_ready, keyboard_frame_error;
    logic mouse_clk, mouse_data, mouse_clk_low, mouse_data_low, mouse_send_ready;
    logic [22: 0] flash_addr;
    logic [ 7: 0] flash_dq, flash_data;
    logic flash_ce_n, flash_oe_n, flash_we_n, flash_rst_n, flash_wp_n, flash_ready;
    logic [19: 0] sram_addr;
    logic [15: 0] sram_dq, sram_data;
    logic [ 1: 0] sram_data_oe;
    logic sram_lb_n, sram_ub_n, sram_oe_n, sram_we_n;
    logic sd_clk, sd_cmd, sd_card_cmd, sd_card_cmd_oe, sd_card_dat_oe;
    logic [ 3: 0] sd_dat, sd_card_dat;
    logic [ 7: 0] boot_program [0:237];
    localparam logic [24: 0] LP_SOURCE_LO = {2'b10, 13'h0000, 10'h080};
    localparam logic [24: 0] LP_SOURCE_HI = {2'b10, 13'h0000, 10'h081};
    localparam logic [24: 0] LP_COPY_LO   = {2'b10, 13'h0000, 10'h082};
    localparam logic [24: 0] LP_COPY_HI   = {2'b10, 13'h0000, 10'h083};
    localparam logic [24: 0] LP_KEY_BYTE  = {2'b10, 13'h0000, 10'h084};
    localparam logic [24: 0] LP_SD_WORD   = {2'b10, 13'h0000, 10'h086};
    localparam logic [24: 0] LP_SD_WRITTEN_WORD = {2'b10, 13'h0000, 10'h088};
    localparam logic [24: 0] LP_FLASH_WORD = {2'b10, 13'h0000, 10'h08a};
    localparam logic [24: 0] LP_FLASH_STATUS = {2'b10, 13'h0000, 10'h08c};
    localparam logic [63: 0] LP_FLASH_MAGIC = 64'h3143_4446_3638_584f;

    x86_soc_on_de2_115 #(
        .P_BIOS_INIT_FILE ("")
    ) board (
        .CLOCK_50       (clk),
        .CLOCK2_50      (clk),
        .CLOCK3_50      (clk),
        .ENETCLK_25     (1'b0),
        .SMA_CLKIN      ('0),
        .SMA_CLKOUT     (),
        .LEDG           (),
        .LEDR           (),
        .KEY            ({3'b111, rst_n}),
        .SW             (18'h00000),
        .HEX0           (),
        .HEX1           (),
        .HEX2           (),
        .HEX3           (),
        .HEX4           (),
        .HEX5           (),
        .HEX6           (),
        .HEX7           (),
        .LCD_BLON       (),
        .LCD_DATA       (),
        .LCD_EN         (),
        .LCD_ON         (),
        .LCD_RS         (),
        .LCD_RW         (),
        .UART_CTS       (),
        .UART_RTS       ('0),
        .UART_RXD       ('0),
        .UART_TXD       (),
        .PS2_CLK        (ps2_clk),
        .PS2_DAT        (ps2_data),
        .PS2_CLK2       (mouse_clk),
        .PS2_DAT2       (mouse_data),
        .SD_CLK         (sd_clk),
        .SD_CMD         (sd_cmd),
        .SD_DAT         (sd_dat),
        .SD_WP_N        (1'b1),
        .VGA_B          (),
        .VGA_BLANK_N    (vga_blank_n),
        .VGA_CLK        (vga_clk),
        .VGA_G          (),
        .VGA_HS         (),
        .VGA_R          (),
        .VGA_SYNC_N     (vga_sync_n),
        .VGA_VS         (),
        .AUD_ADCDAT     ('0),
        .AUD_ADCLRCK    (),
        .AUD_BCLK       (),
        .AUD_DACDAT     (),
        .AUD_DACLRCK    (),
        .AUD_XCK        (),
        .EEP_I2C_SCLK   (eep_scl),
        .EEP_I2C_SDAT   (eep_sda),
        .I2C_SCLK       (),
        .I2C_SDAT       (),
        .ENET0_GTX_CLK  (),
        .ENET0_INT_N    ('0),
        .ENET0_MDC      (),
        .ENET0_MDIO     ('0),
        .ENET0_RST_N    (),
        .ENET0_RX_CLK   ('0),
        .ENET0_RX_COL   ('0),
        .ENET0_RX_CRS   ('0),
        .ENET0_RX_DATA  ('0),
        .ENET0_RX_DV    ('0),
        .ENET0_RX_ER    ('0),
        .ENET0_TX_CLK   ('0),
        .ENET0_TX_DATA  (),
        .ENET0_TX_EN    (),
        .ENET0_TX_ER    (),
        .ENET0_LINK100  ('0),
        .ENET1_GTX_CLK  (),
        .ENET1_INT_N    ('0),
        .ENET1_MDC      (),
        .ENET1_MDIO     ('0),
        .ENET1_RST_N    (),
        .ENET1_RX_CLK   ('0),
        .ENET1_RX_COL   ('0),
        .ENET1_RX_CRS   ('0),
        .ENET1_RX_DATA  ('0),
        .ENET1_RX_DV    ('0),
        .ENET1_RX_ER    ('0),
        .ENET1_TX_CLK   ('0),
        .ENET1_TX_DATA  (),
        .ENET1_TX_EN    (),
        .ENET1_TX_ER    (),
        .ENET1_LINK100  ('0),
        .TD_CLK27       ('0),
        .TD_DATA        ('0),
        .TD_HS          ('0),
        .TD_RESET_N     (),
        .TD_VS          ('0),
        .OTG_DATA       (),
        .OTG_ADDR       (),
        .OTG_CS_N       (),
        .OTG_WR_N       (),
        .OTG_RD_N       (),
        .OTG_INT        ('0),
        .OTG_RST_N      (),
        .IRDA_RXD       ('0),
        .DRAM_ADDR      (dram_addr),
        .DRAM_BA        (dram_ba),
        .DRAM_CAS_N     (dram_cas_n),
        .DRAM_CKE       (dram_cke),
        .DRAM_CLK       (dram_clk),
        .DRAM_CS_N      (dram_cs_n),
        .DRAM_DQ        (dram_dq),
        .DRAM_DQM       (dram_dqm),
        .DRAM_RAS_N     (dram_ras_n),
        .DRAM_WE_N      (dram_we_n),
        .SRAM_ADDR      (sram_addr),
        .SRAM_CE_N      (sram_ce_n),
        .SRAM_DQ        (sram_dq),
        .SRAM_LB_N      (sram_lb_n),
        .SRAM_OE_N      (sram_oe_n),
        .SRAM_UB_N      (sram_ub_n),
        .SRAM_WE_N      (sram_we_n),
        .FL_ADDR        (flash_addr),
        .FL_CE_N        (flash_ce_n),
        .FL_DQ          (flash_dq),
        .FL_OE_N        (flash_oe_n),
        .FL_RST_N       (flash_rst_n),
        .FL_RY          (flash_ready),
        .FL_WE_N        (flash_we_n),
        .FL_WP_N        (flash_wp_n),
        .GPIO           (),
        .HSMC_CLKIN_P1  ('0),
        .HSMC_CLKIN_P2  ('0),
        .HSMC_CLKIN0    ('0),
        .HSMC_CLKOUT_P1 (),
        .HSMC_CLKOUT_P2 (),
        .HSMC_CLKOUT0   (),
        .HSMC_D         (),
        .HSMC_RX_D_P    ('0),
        .HSMC_TX_D_P    (),
        .EX_IO          ()
    );

    pullup (sd_cmd);
    pullup (sd_dat[0]);
    pullup (sd_dat[1]);
    pullup (sd_dat[2]);
    pullup (sd_dat[3]);
    assign sd_cmd = sd_card_cmd_oe ? sd_card_cmd : 1'bz;
    assign sd_dat = sd_card_dat_oe ? sd_card_dat : 4'hz;

    sd_card_model #(
        .P_SECTORS (2)
    ) sd_card (
        .i_sd_clk           (sd_clk),
        .i_cmd              (sd_cmd),
        .i_host_cmd_oe      (board.u_openx86_soc.sdio_cmd_oe),
        .i_dat              (sd_dat),
        .i_host_dat_oe      (board.u_openx86_soc.sdio_dat_oe),
        .i_corrupt_data_crc (1'b0),
        .o_cmd              (sd_card_cmd),
        .o_cmd_oe           (sd_card_cmd_oe),
        .o_dat              (sd_card_dat),
        .o_dat_oe           (sd_card_dat_oe),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    assign flash_dq = (!flash_ce_n && !flash_oe_n && flash_we_n && flash_rst_n) ? flash_data : 8'hzz;

    parallel_nor_flash_model flash (
        .i_addr       (flash_addr),
        .i_data       (flash_dq),
        .i_drive      (board.flash_data_oe),
        .i_ce_n       (flash_ce_n),
        .i_oe_n       (flash_oe_n),
        .i_we_n       (flash_we_n),
        .i_rst_n      (flash_rst_n),
        .i_wp_n       (flash_wp_n),
        .i_force_busy (1'b0),
        .o_data       (flash_data),
        .o_ready      (flash_ready)
    );

    assign sram_dq[ 7: 0] = sram_data_oe[0] ? sram_data[ 7: 0] : 8'hzz;
    assign sram_dq[15: 8] = sram_data_oe[1] ? sram_data[15: 8] : 8'hzz;

    is61wv102416_model sram (
        .i_addr    (sram_addr),
        .i_data    (sram_dq),
        .i_ce_n    (sram_ce_n),
        .i_oe_n    (sram_oe_n),
        .i_we_n    (sram_we_n),
        .i_lb_n    (sram_lb_n),
        .i_ub_n    (sram_ub_n),
        .o_data    (sram_data),
        .o_data_oe (sram_data_oe),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    pullup (ps2_clk);
    pullup (ps2_data);
    assign ps2_clk  = keyboard_clk_low  ? 1'b0 : 1'bz;
    assign ps2_data = keyboard_data_low ? 1'b0 : 1'bz;

    ps2_keyboard_model #(
        .P_HALF_CYCLES (40)
    ) keyboard (
        .i_ps2_clk        (ps2_clk),
        .i_ps2_data       (ps2_data),
        .i_send_valid     (keyboard_send_valid),
        .i_send_byte      (8'h1c),
        .o_send_ready     (keyboard_send_ready),
        .o_clk_drive_low  (keyboard_clk_low),
        .o_data_drive_low (keyboard_data_low),
        .o_command_strobe (),
        .o_command        (),
        .o_frame_error    (keyboard_frame_error),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    pullup (mouse_clk);
    pullup (mouse_data);
    assign mouse_clk  = mouse_clk_low  ? 1'b0 : 1'bz;
    assign mouse_data = mouse_data_low ? 1'b0 : 1'bz;

    ps2_mouse_model #(
        .P_HALF_CYCLES (40)
    ) mouse (
        .i_ps2_clk        (mouse_clk),
        .i_ps2_data       (mouse_data),
        .i_send_valid     (1'b0),
        .i_send_byte      (8'h00),
        .o_send_ready     (mouse_send_ready),
        .o_clk_drive_low  (mouse_clk_low),
        .o_data_drive_low (mouse_data_low),
        .o_command_strobe (),
        .o_command        (),
        .o_frame_error    (),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    pullup (eep_sda);
    assign eep_sda = eep_sda_low ? 1'b0 : 1'bz;

    eeprom_24lc32_model eeprom (
        .i_scl           (eep_scl),
        .i_sda           (eep_sda),
        .i_wp            (1'b0),
        .o_sda_drive_low (eep_sda_low),
        .o_busy          (eep_busy),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    assign dram_dq[7: 0]  = dram_data_oe[0] ? dram_data_out[7: 0]  : 8'hzz;
    assign dram_dq[15: 8] = dram_data_oe[1] ? dram_data_out[15: 8] : 8'hzz;

    is42s16320b_model #(
        .P_TRCD           (1),
        .P_TRP            (1),
        .P_TRAS           (3),
        .P_TRC            (4),
        .P_TRFC           (4),
        .P_TWR            (1),
        .P_TMRD           (2),
        .P_POWERUP_CYCLES (10000)
    ) dram (
        .i_addr  (dram_addr),
        .i_ba    (dram_ba),
        .i_cke   (dram_cke),
        .i_cs_n  (dram_cs_n),
        .i_ras_n (dram_ras_n),
        .i_cas_n (dram_cas_n),
        .i_we_n  (dram_we_n),
        .i_dqm   (dram_dqm[1: 0]),
        .i_dq    (dram_dq[15: 0]),
        .i_dq_oe (board.u_openx86_soc.sdram_phy_dq_oe),
        .o_dq    (dram_data_out),
        .o_dq_oe (dram_data_oe),
        .clk     (dram_clk),
        .rst_n   (rst_n)
    );

    always #10 clk = ~clk;

    // A reset-vector jump enters a short ROM program that writes and copies a
    // dword through the real CPU, bus, SDRAM controller and external DQ pins.
    initial begin
        board.u_openx86_soc.u_bios_24lc32.mem[17'h1fff0] = 8'hea;
        board.u_openx86_soc.u_bios_24lc32.mem[17'h1fff1] = 8'h00;
        board.u_openx86_soc.u_bios_24lc32.mem[17'h1fff2] = 8'h00;
        board.u_openx86_soc.u_bios_24lc32.mem[17'h1fff3] = 8'h00;
        board.u_openx86_soc.u_bios_24lc32.mem[17'h1fff4] = 8'hf0;
        $readmemh("tb/board/de2_115_boot.hex", boot_program);
        for (int i = 0; i < 238; i++)
            board.u_openx86_soc.u_bios_24lc32.mem[17'h10000 + 17'(i)] = boot_program[i];
        for (int i = 0; i < 1024; i++) sd_card.image[i] = 8'(i) ^ 8'h5a;
        #1;
        for (int i = 0; i < 8; i++)
            flash.mem[23'h010000 + 23'(i)] = LP_FLASH_MAGIC[8*i +: 8];
        for (int i = 0; i < 512; i++)
            flash.mem[23'h010200 + 23'(i)] = 8'(i) ^ 8'ha3;
    end

    initial begin
        int cycles;
        logic [24: 0] dma_address;
        logic [15: 0] dma_expected;
        clk                 = 1'b0;
        rst_n               = 1'b0;
        keyboard_send_valid = 1'b0;
        #41;
        if (vga_clk !== 1'b0)
            $fatal(1, "VGA clock not held low in reset");
        rst_n = 1'b1;
        repeat (20) begin
            @(posedge vga_clk);
            #1;
            if (!vga_sync_n || !vga_blank_n || dram_dqm[3:2] !== 2'b11)
                $fatal(1, "Board video or SDRAM lane configuration failed");
            if (!sram_ce_n)
                $fatal(1, "Unimplemented SRAM controller is not idle");
            if (sram_data_oe != 2'b00)
                $fatal(1, "Unselected SRAM drove its data bus");
            if (eep_scl || eep_sda_low || eep_busy)
                $fatal(1, "Unimplemented EEPROM controller is not idle");
            if (mouse_send_ready || !mouse_clk || !mouse_data)
                $fatal(1, "PS/2 mouse did not enter its idle state");
        end
        cycles = 0;
        while (((dram.mem.exists(LP_COPY_LO) == 0) || (dram.mem.exists(LP_COPY_HI) == 0)) && cycles < 250000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if ((dram.mem.exists(LP_SOURCE_LO) == 0) || (dram.mem.exists(LP_SOURCE_HI) == 0) ||
            (dram.mem.exists(LP_COPY_LO) == 0) || (dram.mem.exists(LP_COPY_HI) == 0))
            $fatal(1, "Board CPU did not complete SDRAM write and copy");
        if (dram.mem[LP_SOURCE_LO] !== 16'h5678 || dram.mem[LP_SOURCE_HI] !== 16'h1234 ||
            dram.mem[LP_COPY_LO] !== 16'h5678 || dram.mem[LP_COPY_HI] !== 16'h1234)
            $fatal(1, "Board SDRAM data mismatch after CPU write and copy");
        if (!keyboard_send_ready) $fatal(1, "Board keyboard is not ready");
        keyboard_send_valid = 1'b1;
        @(negedge clk);
        keyboard_send_valid = 1'b0;
        cycles = 0;
        while (dram.mem.exists(LP_KEY_BYTE) == 0 && cycles < 250000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (dram.mem.exists(LP_KEY_BYTE) == 0 || dram.mem[LP_KEY_BYTE][7: 0] !== 8'h1c || keyboard_frame_error)
            $fatal(1, "Board PS/2 key did not reach CPU and SDRAM");
        cycles = 0;
        while (dram.mem.exists(LP_SD_WORD) == 0 && cycles < 1000000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (dram.mem.exists(LP_SD_WORD) == 0 || dram.mem[LP_SD_WORD] !== 16'h5b5a)
            $fatal(1, "Board SD sector did not reach CPU and SDRAM");
        cycles = 0;
        while (dram.mem.exists(LP_SD_WRITTEN_WORD) == 0 && cycles < 1000000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (dram.mem.exists(LP_SD_WRITTEN_WORD) == 0 || dram.mem[LP_SD_WRITTEN_WORD] !== 16'ha55a)
            $fatal(1, "Board SD write readback did not reach CPU and SDRAM");
        for (int i = 0; i < 512; i++) begin
            if (sd_card.image[i] !== (i[0] ? 8'ha5 : 8'h5a))
                $fatal(1, "Board SD write did not persist byte %0d", i);
        end
        cycles = 0;
        while ((dram.mem.exists(LP_FLASH_WORD) == 0 || dram.mem.exists(LP_FLASH_STATUS) == 0) &&
               cycles < 1000000) begin
            @(negedge clk);
            cycles = cycles + 1;
        end
        if (dram.mem.exists(LP_FLASH_WORD) == 0 || dram.mem.exists(LP_FLASH_STATUS) == 0)
            $fatal(1, "Board Flash floppy transfer timed out: FDC=%0d media=%0d",
                   board.u_openx86_soc.u_bus_controller.u_chip_fdc.fdc_state,
                   board.u_openx86_soc.g_floppy.u_media.media_state);
        if (dram.mem[LP_FLASH_WORD] !== 16'ha2a3 || dram.mem[LP_FLASH_STATUS][7: 0] !== 8'h00)
            $fatal(1, "Board Flash floppy data=%h FDC status=%h present=%b media=%0d dma=%h,%h,%h,%h",
                   dram.mem[LP_FLASH_WORD], dram.mem[LP_FLASH_STATUS][7: 0],
                   board.u_openx86_soc.floppy_present,
                   board.u_openx86_soc.g_floppy.u_media.media_state,
                   dram.mem[{2'b11, 13'h0000, 10'h000}],
                   dram.mem[{2'b11, 13'h0000, 10'h001}],
                   dram.mem[{2'b11, 13'h0000, 10'h002}],
                   dram.mem[{2'b11, 13'h0000, 10'h003}]);
        for (int i = 0; i < 256; i++) begin
            dma_address = {2'b11, 13'h0000, 10'(i)};
            dma_expected = {(8'(2*i+1) ^ 8'ha3), (8'(2*i) ^ 8'ha3)};
            if (dram.mem.exists(dma_address) == 0 || dram.mem[dma_address] !== dma_expected)
                $fatal(1, "Board Flash floppy DMA mismatch at word %0d", i);
        end
        rst_n = 1'b0;
        #1;
        if (vga_clk !== 1'b0)
            $fatal(1, "VGA clock did not reset");
        $display("PASS x86_soc_on_de2_115_tb");
        $finish;
    end

endmodule
