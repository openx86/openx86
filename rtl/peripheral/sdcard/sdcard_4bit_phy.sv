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
//  File       : sdcard_4bit_phy.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SD card four bit PHY forwarding.
// ----------------------------------------------------------------------------
//  Description:
//  The PHY forwards the SD clock, command and four data bits between the
//  controller and board signals. Output enables and pad readback pass through
//  combinationally without added latency.
// ============================================================================

module sdcard_4bit_phy (
    input  logic        i_sd_clk, // internally generated SD clock toward the pad
    input  logic        i_host_cmd_out, // controller-side CMD drive level
    input  logic        i_host_cmd_oe, // controller-side CMD output enable
    output logic        o_host_cmd_in, // readback of pad CMD (including external device drive)
    input  logic [3: 0] i_host_dat_out, // controller-side DAT drive
    input  logic        i_host_dat_oe, // controller-side DAT output enable
    output logic [3: 0] o_host_dat_in, // readback of pad DAT
    output logic        o_sdcard_4bit_phy_clk, // output to board-level SD_CLK
    output logic        o_sdcard_4bit_phy_cmd_out, // CMD output to IOBUF/PAD
    output logic        o_sdcard_4bit_phy_cmd_oe, // CMD tri-state enable
    input  logic        i_sdcard_4bit_phy_cmd_in, // readback from board-level CMD pad
    output logic [3: 0] o_sdcard_4bit_phy_dat_out, // DAT to PAD
    output logic        o_sdcard_4bit_phy_dat_oe, // DAT tri-state enable
    input  logic [3: 0] i_sdcard_4bit_phy_dat_in // readback from board-level DAT pad
);

    // clock passthrough to the board
    assign o_sdcard_4bit_phy_clk = i_sd_clk;

    // CMD data-line forwarding (direct-connect model between PAD and controller sides)
    assign o_sdcard_4bit_phy_cmd_out = i_host_cmd_out;
    assign o_sdcard_4bit_phy_cmd_oe = i_host_cmd_oe;
    assign o_host_cmd_in = i_sdcard_4bit_phy_cmd_in;

    // DAT[3: 0] forwarding
    assign o_sdcard_4bit_phy_dat_out = i_host_dat_out;
    assign o_sdcard_4bit_phy_dat_oe = i_host_dat_oe;
    assign o_host_dat_in = i_sdcard_4bit_phy_dat_in;

endmodule
