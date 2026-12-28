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
//  File   : sdcard_4bit_phy.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  SD card 4-bit physical-layer pad interface providing clock/command/data
//  tri-state drivers and input sampling.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_sd_clk, i_host_cmd_out, i_host_cmd_oe,
//  i_host_dat_out, i_host_dat_oe, i_sd_cmd_in and i_sd_dat_in.
//
//  The output interface includes o_host_cmd_in, o_host_dat_in, o_sd_clk_pin,
//  o_sd_cmd_out, o_sd_cmd_oe, o_sd_dat_out and o_sd_dat_oe.
//
//  Continuous assignments include o_sd_clk_pin = i_sd_clk; o_sd_cmd_out =
//  i_host_cmd_out; o_sd_cmd_oe = i_host_cmd_oe; o_host_cmd_in = i_sd_cmd_in;
//  o_sd_dat_out = i_host_dat_out.
// ============================================================================

module sdcard_4bit_phy (
    input  logic        i_sd_clk,        // internally generated SD clock toward the pad
    input  logic        i_host_cmd_out,  // controller-side CMD drive level
    input  logic        i_host_cmd_oe,   // controller-side CMD output enable
    output logic        o_host_cmd_in,   // readback of pad CMD (including external device drive)
    input  logic [3: 0] i_host_dat_out,  // controller-side DAT drive
    input  logic        i_host_dat_oe,   // controller-side DAT output enable
    output logic [3: 0] o_host_dat_in,   // readback of pad DAT
    output logic        o_sd_clk_pin,    // output to board-level SD_CLK
    output logic        o_sd_cmd_out,    // CMD output to IOBUF/PAD
    output logic        o_sd_cmd_oe,     // CMD tri-state enable
    input  logic        i_sd_cmd_in,     // readback from board-level CMD pad
    output logic [3: 0] o_sd_dat_out,    // DAT to PAD
    output logic        o_sd_dat_oe,     // DAT tri-state enable
    input  logic [3: 0] i_sd_dat_in      // readback from board-level DAT pad
);

    // clock passthrough to the board
    assign o_sd_clk_pin = i_sd_clk;

    // CMD data-line forwarding (direct-connect model between PAD and controller sides)
    assign o_sd_cmd_out = i_host_cmd_out;
    assign o_sd_cmd_oe = i_host_cmd_oe;
    assign o_host_cmd_in = i_sd_cmd_in;

    // DAT[3: 0] forwarding
    assign o_sd_dat_out = i_host_dat_out;
    assign o_sd_dat_oe = i_host_dat_oe;
    assign o_host_dat_in = i_sd_dat_in;

endmodule
