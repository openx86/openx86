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
//  File       : sdcard_4bit_phy_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SD card PHY forwarding verification.
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking simulation of the sdcard_4bit_phy interface.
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
        .i_sd_clk                  (sd_clk),
        .i_host_cmd_out            (host_cmd_out),
        .i_host_cmd_oe             (host_cmd_oe),
        .o_host_cmd_in             (host_cmd_in),
        .i_host_dat_out            (host_dat_out),
        .i_host_dat_oe             (host_dat_oe),
        .o_host_dat_in             (host_dat_in),
        .o_sdcard_4bit_phy_clk     (sd_clk_pin),
        .o_sdcard_4bit_phy_cmd_out (sd_cmd_out),
        .o_sdcard_4bit_phy_cmd_oe  (sd_cmd_oe),
        .i_sdcard_4bit_phy_cmd_in  (sd_cmd_in),
        .o_sdcard_4bit_phy_dat_out (sd_dat_out),
        .o_sdcard_4bit_phy_dat_oe  (sd_dat_oe),
        .i_sdcard_4bit_phy_dat_in  (sd_dat_in)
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
