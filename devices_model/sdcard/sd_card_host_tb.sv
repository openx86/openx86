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
//  File        : sd_card_host_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SD host initialization and sector read against card model
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench pairing the SD native host with the card model to
//  check initialization and sector read data.
// ============================================================================

`include "devices_model/sdcard/sd_card_model.svh"
module sd_card_host_tb;

    logic clk, rst_n, start, write_access, busy, done, error, payload_we;
    logic [31: 0] lba;
    logic [ 8: 0] payload_addr;
    logic [ 8: 0] write_addr;
    logic [ 7: 0] payload_data;
    logic sd_clk, host_cmd, host_cmd_oe, bus_cmd, card_cmd, card_cmd_oe;
    logic [ 3: 0] host_dat, card_dat, bus_dat;
    logic host_dat_oe, card_dat_oe;
    logic corrupt_crc, expect_error, saw_error;
    logic [ 7: 0] expected_xor;
    int payload_count;

    assign bus_cmd = host_cmd_oe ? host_cmd : card_cmd_oe ? card_cmd : 1'b1;
    assign bus_dat = host_dat_oe ? host_dat : card_dat_oe ? card_dat : 4'hf;

    sdcard_native_host_4bit host (
        .i_start                                    (start),
        .i_write                                    (write_access),
        .i_lba                                      (lba),
        .i_write_data                               (8'(write_addr) ^ 8'ha5),
        .o_write_addr                               (write_addr),
        .o_busy                                     (busy),
        .o_done                                     (done),
        .o_err                                      (error),
        .o_payload_we                               (payload_we),
        .o_payload_addr                             (payload_addr),
        .o_payload_data                             (payload_data),
        .o_sdcard_native_host_4bit_phy_clk          (sd_clk),
        .o_sdcard_native_host_4bit_phy_cmd_out      (host_cmd),
        .o_sdcard_native_host_4bit_phy_cmd_oe       (host_cmd_oe),
        .i_sdcard_native_host_4bit_phy_cmd_in       (bus_cmd),
        .o_sdcard_native_host_4bit_phy_dat_out      (host_dat),
        .o_sdcard_native_host_4bit_phy_dat_oe       (host_dat_oe),
        .i_sdcard_native_host_4bit_phy_dat_in       (bus_dat),
        .clk                                        (clk),
        .rst_n                                      (rst_n)
    );

    sd_card_model #(
        .P_SECTORS                (2),
        .P_INITIAL_BUSY_RESPONSES (1)
    ) card (
        .i_sd_clk           (sd_clk),
        .i_cmd              (bus_cmd),
        .i_host_cmd_oe      (host_cmd_oe),
        .i_dat              (bus_dat),
        .i_host_dat_oe      (host_dat_oe),
        .i_corrupt_data_crc (corrupt_crc),
        .o_cmd              (card_cmd),
        .o_cmd_oe           (card_cmd_oe),
        .o_dat              (card_dat),
        .o_dat_oe           (card_dat_oe),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    always #10 clk = ~clk;

    always @(negedge clk) begin
        if (!rst_n) payload_count = 0;
        else if (payload_we) begin
            if (payload_addr !== 9'(payload_count) || payload_data !== (8'(payload_count) ^ expected_xor))
                $fatal(1, "SD host payload byte %0d mismatch", payload_count);
            payload_count = payload_count + 1;
        end
        if (rst_n && error) begin
            if (!expect_error) $fatal(1, "SD host reported an unexpected error");
            saw_error = 1'b1;
        end
    end

    initial begin
        clk   = 1'b0;
        rst_n = 1'b0;
        start = 1'b0;
        write_access = 1'b0;
        lba   = 32'd1;
        corrupt_crc = 1'b0;
        expect_error = 1'b0;
        saw_error = 1'b0;
        expected_xor = 8'h5a;
        repeat (4) @(negedge clk);
        for (int i = 0; i < 1024; i++) card.image[i] = 8'(i) ^ 8'h5a;
        rst_n = 1'b1;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (done);
        @(negedge clk);
        if (payload_count != 512) $fatal(1, "SD host returned %0d bytes", payload_count);
        repeat (20) @(negedge sd_clk);
        payload_count = 0;
        corrupt_crc = 1'b1;
        expect_error = 1'b1;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (saw_error);
        if (done || payload_count != 512) $fatal(1, "SD data CRC fault was not rejected");
        repeat (20) @(negedge sd_clk);
        expect_error = 1'b0;
        corrupt_crc = 1'b0;
        write_access = 1'b1;
        lba = 32'd0;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (done);
        @(negedge clk);
        for (int i = 0; i < 512; i++) begin
            if (card.image[i] !== (8'(i) ^ 8'ha5))
                $fatal(1, "SD block write byte %0d mismatch", i);
        end
        repeat (20) @(negedge sd_clk);
        write_access = 1'b0;
        expected_xor = 8'ha5;
        payload_count = 0;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (done);
        @(negedge clk);
        if (payload_count != 512) $fatal(1, "SD written block readback was incomplete");
        $display("PASS sd_card_host_tb");
        $finish;
    end

    initial begin
        #20000000;
        $fatal(1, "SD host test timed out");
    end

endmodule
