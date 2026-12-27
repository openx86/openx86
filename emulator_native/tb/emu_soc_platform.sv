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
//  File        : emu_soc_platform.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared SoC platform for emulator boot scenarios
// ----------------------------------------------------------------------------
//  Module Overview:
//  Reusable emulator SoC platform that instantiates the CPU, memory, chipset,
//  VGA, PS/2 and flash models behind a common clock, reset and trace
//  interface.
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"

module emu_soc_platform #(
    parameter bit P_USE_SDIO_DISK      = 1'b0,
    parameter bit P_USE_PS2_PHY        = 1'b1,
    parameter bit P_BEHAVIORAL_MEM     = 1'b1,
    parameter int P_DISK_SECTOR_COUNT  = 2880,
    parameter string P_BIOS_INIT_FILE  = "",
    parameter bit P_ENABLE_FLOPPY      = 1'b0,
    parameter int P_FLASH_RESET_CYCLES = 8
) (
    output logic         o_vga_hsync,
    output logic         o_vga_vsync,
    output logic [3: 0]  o_vga_r,
    output logic [3: 0]  o_vga_g,
    output logic [3: 0]  o_vga_b,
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
    output logic         o_sdio_clk,
    inout  logic         io_sdio_cmd,
    inout  logic [3: 0]  io_sdio_dat,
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
    input  logic         clk,
    input  logic         rst_n
);

    import emu_trace_pkg::*;
    logic [31: 0] capture_frames;
    logic [31: 0] saved_frames;
    logic         capture_enabled;
    logic [31: 0] capture_cycle;
    string        capture_dir;
    logic [22: 0] phy_flash_addr;
    logic [ 7: 0] phy_flash_d;
    logic         phy_flash_d_oe;
    logic [ 7: 0] phy_flash_q;
    logic         phy_flash_ready;
    logic         phy_flash_ce_n;
    logic         phy_flash_oe_n;
    logic         phy_flash_we_n;
    logic         phy_flash_rst_n;
    logic         phy_flash_wp_n;

    initial begin
        capture_enabled = $value$plusargs("EMU_RUN_DIR=%s", capture_dir);
        if (capture_enabled)
            emu_trace_open("soc_boot", 100000000, 640, 480);
    end

    always @(negedge clk or negedge rst_n) begin
        if (!rst_n)
            capture_cycle = 0;
        else if (capture_enabled) begin
            capture_cycle = capture_cycle + 1;
            if (u_soc.u_bus_controller.u_chip_com1.thr_write_pulse)
                emu_uart(capture_cycle, u_soc.u_bus_controller.u_chip_com1.thr_shadow);
            if (u_soc.u_bus_controller.u_chip_com1.i_rx_push) begin
                $fdisplay(g_trace_fd, "UART_RX\t%0d\t%02x", capture_cycle,
                          u_soc.u_bus_controller.u_chip_com1.i_rx_data);
                $fflush(g_trace_fd);
            end
        end
    end

    task automatic trace_key(input logic [7: 0] data);
        if (capture_enabled)
            emu_key(capture_cycle, data);
    endtask

    emu_vga_recorder u_capture (
        .i_pix_valid        (u_soc.u_vga.video_active),
        .i_pix_x            (u_soc.u_vga.h_count),
        .i_pix_y            (u_soc.u_vga.v_count),
        .i_pix_r            (o_vga_r),
        .i_pix_g            (o_vga_g),
        .i_pix_b            (o_vga_b),
        .i_frame_end        ((u_soc.u_vga.h_count == 10'd799) && (u_soc.u_vga.v_count == 10'd524)),
        .i_hsync            (o_vga_hsync),
        .i_vsync            (o_vga_vsync),
        .o_completed_frames (capture_frames),
        .o_saved_frames     (saved_frames),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    if (P_ENABLE_FLOPPY) begin : g_flash
        parallel_nor_flash_model u_nor (
            .i_addr       (phy_flash_addr),
            .i_data       (phy_flash_d),
            .i_drive      (phy_flash_d_oe),
            .i_ce_n       (phy_flash_ce_n),
            .i_oe_n       (phy_flash_oe_n),
            .i_we_n       (phy_flash_we_n),
            .i_rst_n      (phy_flash_rst_n),
            .i_wp_n       (phy_flash_wp_n),
            .i_force_busy (1'b0),
            .o_data       (phy_flash_q),
            .o_ready      (phy_flash_ready)
        );
    end else begin : g_no_flash
        assign phy_flash_q     = 8'hFF;
        assign phy_flash_ready = 1'b1;
    end

    openx86_soc_top #(
        .P_USE_SDIO_DISK      (P_USE_SDIO_DISK),
        .P_USE_PS2_PHY        (P_USE_PS2_PHY),
        .P_BEHAVIORAL_MEM     (P_BEHAVIORAL_MEM),
        .P_DISK_SECTOR_COUNT  (P_DISK_SECTOR_COUNT),
        .P_BIOS_INIT_FILE     (P_BIOS_INIT_FILE),
        .P_ENABLE_FLOPPY      (P_ENABLE_FLOPPY),
        .P_FLASH_RESET_CYCLES (P_FLASH_RESET_CYCLES)
    ) u_soc (
        .o_vga_hsync                       (o_vga_hsync),
        .o_vga_vsync                       (o_vga_vsync),
        .o_vga_r                           (o_vga_r),
        .o_vga_g                           (o_vga_g),
        .o_vga_b                           (o_vga_b),
        .o_ps2_kbd_clk_out                 (o_ps2_kbd_clk_out),
        .o_ps2_kbd_clk_oe                  (o_ps2_kbd_clk_oe),
        .i_ps2_kbd_clk_in                  (i_ps2_kbd_clk_in),
        .o_ps2_kbd_dat_out                 (o_ps2_kbd_dat_out),
        .o_ps2_kbd_dat_oe                  (o_ps2_kbd_dat_oe),
        .i_ps2_kbd_dat_in                  (i_ps2_kbd_dat_in),
        .o_ps2_aux_clk_out                 (o_ps2_aux_clk_out),
        .o_ps2_aux_clk_oe                  (o_ps2_aux_clk_oe),
        .i_ps2_aux_clk_in                  (i_ps2_aux_clk_in),
        .o_ps2_aux_dat_out                 (o_ps2_aux_dat_out),
        .o_ps2_aux_dat_oe                  (o_ps2_aux_dat_oe),
        .i_ps2_aux_dat_in                  (i_ps2_aux_dat_in),
        .o_sdio_clk                        (o_sdio_clk),
        .o_openx86_soc_top_phy_flash_addr  (phy_flash_addr),
        .o_openx86_soc_top_phy_flash_d     (phy_flash_d),
        .o_openx86_soc_top_phy_flash_d_oe  (phy_flash_d_oe),
        .i_openx86_soc_top_phy_flash_d     (phy_flash_q),
        .i_openx86_soc_top_phy_flash_ready (phy_flash_ready),
        .o_openx86_soc_top_phy_flash_ce_n  (phy_flash_ce_n),
        .o_openx86_soc_top_phy_flash_oe_n  (phy_flash_oe_n),
        .o_openx86_soc_top_phy_flash_we_n  (phy_flash_we_n),
        .o_openx86_soc_top_phy_flash_rst_n (phy_flash_rst_n),
        .o_openx86_soc_top_phy_flash_wp_n  (phy_flash_wp_n),
        .io_sdio_cmd                       (io_sdio_cmd),
        .io_sdio_dat                       (io_sdio_dat),
        .o_sdram_clk                       (o_sdram_clk),
        .o_sdram_cke                       (o_sdram_cke),
        .o_sdram_cs_n                      (o_sdram_cs_n),
        .o_sdram_ras_n                     (o_sdram_ras_n),
        .o_sdram_cas_n                     (o_sdram_cas_n),
        .o_sdram_we_n                      (o_sdram_we_n),
        .o_sdram_ba                        (o_sdram_ba),
        .o_sdram_a                         (o_sdram_a),
        .o_sdram_dqm                       (o_sdram_dqm),
        .io_sdram_dq                       (io_sdram_dq),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

endmodule
