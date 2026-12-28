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
//  File   : sdcard_controller.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  SD card controller implementing command/response protocol, block read/write
//  and sector buffering.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_disk_raddr, i_disk_waddr, i_disk_wdata,
//  i_disk_wdata_hi, i_disk_we, i_disk_we_hi, i_disk_sector_req, among others.
//
//  The output interface includes o_disk_rdata, o_disk_rdata_next,
//  o_disk_sector_ready, o_disk_sector_error, o_sdcard_controller_phy_clk,
//  o_sdcard_controller_phy_cmd_out, o_sdcard_controller_phy_cmd_oe, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates sector_loaded, hold_lba, sd_start, sd_write, sd_lba,
//  sd_active, sector_ready_hold, sector_error_hold and sector_buf.
//
//  Continuous assignments include o_disk_sector_ready = 1'b0;
//  o_disk_sector_error = 1'b0; o_sdcard_controller_phy_clk = 1'b0;
//  o_sdcard_controller_phy_cmd_out = 1'b1; o_sdcard_controller_phy_cmd_oe =
//  1'b0.
//
//  Clocked updates include sector_buf[sd_payload_addr] <= sd_payload_data;
//  hold_lba <= sd_lba; sd_lba <= i_disk_raddr >> 9; sd_write <=
//  i_disk_sector_write.
//
//  The module instantiates sdcard_native_host_4bit (u_sd_host).
// ============================================================================

module sdcard_controller #(
    parameter int P_BYTE_DEPTH    = 512 * 2048,
    parameter bit P_USE_SDIO_DISK = 1'b0
) (
    input  logic [31: 0] i_disk_raddr,                     // disk linear byte read address
    output logic [7: 0]  o_disk_rdata,                     // byte read from the current address
    output logic [7: 0]  o_disk_rdata_next,                // byte at raddr+1 (ATA PIO16)
    input  logic [31: 0] i_disk_waddr,                     // disk linear byte write address
    input  logic [7: 0]  i_disk_wdata,                     // byte to write
    input  logic [7: 0]  i_disk_wdata_hi,                  // high byte for 16-bit PIO write
    input  logic         i_disk_we,                        // write enable (BRAM image path)
    input  logic         i_disk_we_hi,                     // write enable for waddr+1
    input  logic         i_disk_sector_req,                // SDIO mode: request ensuring the current LBA sector is loaded into the buffer
    input  logic         i_disk_sector_write,
    output logic         o_disk_sector_ready,              // sector containing the current read address is ready in sector_buf (pulse/hold see logic)
    output logic         o_disk_sector_error,
    output logic         o_sdcard_controller_phy_clk,      // SD clock down to PHY/card
    output logic         o_sdcard_controller_phy_cmd_out,  // CMD line drive data
    output logic         o_sdcard_controller_phy_cmd_oe,   // CMD output enable
    input  logic         i_sdcard_controller_phy_cmd_in,   // CMD bus readback
    output logic [3: 0]  o_sdcard_controller_phy_dat_out,  // DAT[3: 0] drive
    output logic         o_sdcard_controller_phy_dat_oe,   // DAT output enable
    input  logic [3: 0]  i_sdcard_controller_phy_dat_in,   // DAT bus readback
    input  logic         clk,                              // controller clock
    input  logic         rst_n                             // asynchronous active-low reset
);

    localparam int LP_AW = $clog2(P_BYTE_DEPTH);

    generate
        if (!P_USE_SDIO_DISK) begin : g_bram_only
            // BRAM/image disk (direct byte reads when P_USE_SDIO_DISK=0)
            logic [ 7: 0] image [0:P_BYTE_DEPTH-1];

            // BRAM retains contents across rst_n so TB $fread preload survives reset.
            always_ff @(posedge clk) begin
                if (i_disk_we && (i_disk_waddr < P_BYTE_DEPTH))
                    image[i_disk_waddr[LP_AW-1: 0]] <= i_disk_wdata;
                if (i_disk_we_hi && ((i_disk_waddr + 32'd1) < P_BYTE_DEPTH))
                    image[i_disk_waddr[LP_AW-1: 0] + 1'b1] <= i_disk_wdata_hi;
            end

            // Pure BRAM: combinational image read, returning 0 on out-of-range addresses
            always_comb begin
                if (i_disk_raddr < P_BYTE_DEPTH) // address within image range
                    o_disk_rdata = image[i_disk_raddr[LP_AW-1: 0]];
                else
                    o_disk_rdata = 8'h00; // out-of-range read protection
                if ((i_disk_raddr + 32'd1) < P_BYTE_DEPTH)
                    o_disk_rdata_next = image[i_disk_raddr[LP_AW-1: 0] + 1'b1];
                else
                    o_disk_rdata_next = 8'h00;
            end
            assign o_disk_sector_ready = 1'b0;
            assign o_disk_sector_error = 1'b0;
            assign o_sdcard_controller_phy_clk     = 1'b0;
            assign o_sdcard_controller_phy_cmd_out = 1'b1;
            assign o_sdcard_controller_phy_cmd_oe  = 1'b0;
            assign o_sdcard_controller_phy_dat_out = 4'hF;
            assign o_sdcard_controller_phy_dat_oe  = 1'b0;
        end else begin : g_sdio
            logic [ 7: 0]  sector_buf [0: 511]; // 512-byte buffer for the current sector
            logic          sector_loaded;      // a sector with valid data is loaded
            logic [31: 0]  hold_lba;           // LBA of the currently loaded sector
            logic          sd_start;           // pulse to start the native host
            logic          sd_write;
            logic [31: 0]  sd_lba;             // block address passed to the host
            logic          sd_busy;            // host busy
            logic          sd_done;          // host completed one block
            logic          sd_err;           // host reported an error
            logic          sd_payload_we;    // host write to the sector buffer
            logic [ 8: 0]  sd_payload_addr;
            logic [ 7: 0]  sd_payload_data;
            logic          sd_active;        // load issued and awaiting completion
            logic          sector_ready_hold; // ready latch for handshake with the upstream request
            logic          sector_error_hold;
            logic [ 8: 0]  sd_write_addr;

            // SDIO path: schedule CMD17 to fill sector_buf and maintain sector handshake with IDE
            always_ff @(posedge clk or negedge rst_n) begin
                if (~rst_n) begin
                    sector_loaded        <= 1'b0;
                    hold_lba             <= '0;
                    sd_start             <= 1'b0;
                    sd_write             <= 1'b0;
                    sd_lba               <= '0;
                    sd_active            <= 1'b0;
                    sector_ready_hold    <= 1'b0;
                    sector_error_hold    <= 1'b0;
                end else begin
                    sd_start <= 1'b0;

                    if (sd_payload_we)
                        sector_buf[sd_payload_addr] <= sd_payload_data;

                    if (i_disk_we && i_disk_waddr < P_BYTE_DEPTH) begin
                        sector_buf[i_disk_waddr[ 8: 0]] <= i_disk_wdata;
                        sector_loaded <= 1'b0;
                    end
                    if (i_disk_we_hi && (i_disk_waddr + 32'd1) < P_BYTE_DEPTH) begin
                        sector_buf[i_disk_waddr[ 8: 0] + 9'd1] <= i_disk_wdata_hi;
                        sector_loaded <= 1'b0;
                    end

                    if (sd_start)
                        sector_loaded <= 1'b0;

                    if (!i_disk_sector_req) begin // upstream request dropped: clear completion latches
                        sector_ready_hold <= 1'b0;
                        sector_error_hold <= 1'b0;
                    end else if (sd_err && sd_active) begin
                        sd_active <= 1'b0;
                        sector_error_hold <= 1'b1;
                    end else if (sd_done && sd_active) begin // success: record the LBA and mark the buffer valid
                        sd_active         <= 1'b0;
                        hold_lba          <= sd_lba;
                        sector_loaded     <= 1'b1;
                        sector_ready_hold <= 1'b1;
                    end else if (i_disk_sector_req && !sd_busy && !sd_active &&
                                 !sector_error_hold && !sector_ready_hold) begin
                        if (!i_disk_sector_write && sector_loaded && ((i_disk_raddr >> 9) == hold_lba))
                            sector_ready_hold <= 1'b1;
                        else begin // sector miss: initiate an SDIO read
                            sd_lba    <= i_disk_raddr >> 9;
                            sd_write  <= i_disk_sector_write;
                            sd_start  <= 1'b1;
                            sd_active <= 1'b1;
                        end
                    end
                end
            end

            // Return buffer bytes only when the read address lies in the loaded LBA sector, otherwise 0 (prevents stale data)
            always_comb begin
                if (sector_loaded && ((i_disk_raddr >> 9) == hold_lba)) begin
                    o_disk_rdata      = sector_buf[i_disk_raddr[8: 0]];
                    o_disk_rdata_next = sector_buf[i_disk_raddr[8: 0] + 9'd1];
                end else begin
                    o_disk_rdata      = 8'h00;
                    o_disk_rdata_next = 8'h00;
                end
            end

            assign o_disk_sector_ready = sector_ready_hold;
            assign o_disk_sector_error = sector_error_hold;

            sdcard_native_host_4bit u_sd_host (
                .i_start                               ( sd_start ),
                .i_write                               ( sd_write ),
                .i_lba                                 ( sd_lba ),
                .i_write_data                          ( sector_buf[sd_write_addr] ),
                .o_write_addr                          ( sd_write_addr ),
                .o_busy                                ( sd_busy ),
                .o_done                                ( sd_done ),
                .o_err                                 ( sd_err ),
                .o_payload_we                          ( sd_payload_we ),
                .o_payload_addr                        ( sd_payload_addr ),
                .o_payload_data                        ( sd_payload_data ),
                .o_sdcard_native_host_4bit_phy_clk     ( o_sdcard_controller_phy_clk ),
                .o_sdcard_native_host_4bit_phy_cmd_out ( o_sdcard_controller_phy_cmd_out ),
                .o_sdcard_native_host_4bit_phy_cmd_oe  ( o_sdcard_controller_phy_cmd_oe ),
                .i_sdcard_native_host_4bit_phy_cmd_in  ( i_sdcard_controller_phy_cmd_in ),
                .o_sdcard_native_host_4bit_phy_dat_out ( o_sdcard_controller_phy_dat_out ),
                .o_sdcard_native_host_4bit_phy_dat_oe  ( o_sdcard_controller_phy_dat_oe ),
                .i_sdcard_native_host_4bit_phy_dat_in  ( i_sdcard_controller_phy_dat_in ),
                .clk                                   ( clk ),
                .rst_n                                 ( rst_n )
            );
        end
    endgenerate

endmodule
