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
//  File        : sd_card_timeout_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Check that an absent SD card produces a bounded host error
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench verifying that an absent SD card makes the native
//  host finish with a bounded error instead of hanging.
// ============================================================================

module sd_card_timeout_tb;

    logic clk, rst_n, start, busy, done, error;

    sdcard_native_host_4bit #(
        .P_CLK_HZ           (1_000_000),
        .P_INIT_HZ          (250_000),
        .P_TRANSFER_HZ      (250_000),
        .P_RESPONSE_TIMEOUT (8)
    ) host (
        .i_start                                    (start),
        .i_write                                    (1'b0),
        .i_lba                                      (32'h00000000),
        .i_write_data                               (8'h00),
        .o_write_addr                               (),
        .o_busy                                     (busy),
        .o_done                                     (done),
        .o_err                                      (error),
        .o_payload_we                               (),
        .o_payload_addr                             (),
        .o_payload_data                             (),
        .o_sdcard_native_host_4bit_phy_clk          (),
        .o_sdcard_native_host_4bit_phy_cmd_out      (),
        .o_sdcard_native_host_4bit_phy_cmd_oe       (),
        .i_sdcard_native_host_4bit_phy_cmd_in       (1'b1),
        .o_sdcard_native_host_4bit_phy_dat_out      (),
        .o_sdcard_native_host_4bit_phy_dat_oe       (),
        .i_sdcard_native_host_4bit_phy_dat_in       (4'hf),
        .clk                                        (clk),
        .rst_n                                      (rst_n)
    );

    always #10 clk = ~clk;

    initial begin
        clk   = 1'b0;
        rst_n = 1'b0;
        start = 1'b0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (error);
        if (done) $fatal(1, "Absent SD card reported success");
        @(negedge clk);
        if (busy) $fatal(1, "SD host remained busy after timeout");
        $display("PASS sd_card_timeout_tb");
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "SD absent-card test timed out");
    end

endmodule
