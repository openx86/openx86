// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : sdcard_4bit_phy_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : SD card PHY forwarding verification.
//  Description : Self-checking simulation of the sdcard_4bit_phy interface.
// ============================================================================

`timescale 1ns/1ps

module sdcard_4bit_phy_tb;

    logic sd_clk;
    logic host_cmd_out;
    logic host_cmd_oe;
    logic host_cmd_in;
    logic [3: 0] host_dat_out;
    logic host_dat_oe;
    logic [3: 0] host_dat_in;
    logic sd_clk_pin;
    logic sd_cmd_out;
    logic sd_cmd_oe;
    logic sd_cmd_in;
    logic [3: 0] sd_dat_out;
    logic sd_dat_oe;
    logic [3: 0] sd_dat_in;

    sdcard_4bit_phy dut (
        .i_sd_clk       (sd_clk),
        .i_host_cmd_out (host_cmd_out),
        .i_host_cmd_oe  (host_cmd_oe),
        .o_host_cmd_in  (host_cmd_in),
        .i_host_dat_out (host_dat_out),
        .i_host_dat_oe  (host_dat_oe),
        .o_host_dat_in  (host_dat_in),
        .o_sd_clk_pin   (sd_clk_pin),
        .o_sd_cmd_out   (sd_cmd_out),
        .o_sd_cmd_oe    (sd_cmd_oe),
        .i_sd_cmd_in    (sd_cmd_in),
        .o_sd_dat_out   (sd_dat_out),
        .o_sd_dat_oe    (sd_dat_oe),
        .i_sd_dat_in    (sd_dat_in)
    );

    initial begin
        for (int i = 0; i < 64; i++) begin
            sd_clk = 1'(i);
            host_cmd_out = 1'(i >> 1);
            host_cmd_oe = 1'(i >> 2);
            host_dat_out = 4'(i);
            host_dat_oe = 1'(i >> 3);
            sd_cmd_in = 1'(i >> 4);
            sd_dat_in = ~4'(i);
            #1;
            if (sd_clk_pin !== sd_clk || sd_cmd_out !== host_cmd_out ||
                sd_cmd_oe !== host_cmd_oe || host_cmd_in !== sd_cmd_in ||
                sd_dat_out !== host_dat_out || sd_dat_oe !== host_dat_oe ||
                host_dat_in !== sd_dat_in)
                $fatal(1, "PHY forwarding mismatch");
        end
        $display("PASS sdcard_4bit_phy_tb");
        $finish;
    end

endmodule
