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
//  File        : ps2_mouse_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : PS/2 mouse command and byte-framing model
// ============================================================================

`ifndef OPENX86_PS2_MOUSE_MODEL
`define OPENX86_PS2_MOUSE_MODEL
`include "tb/peripheral/ps2/ps2_keyboard_model.svh"
module ps2_mouse_model #(
    parameter int P_HALF_CYCLES = 1250,
    parameter int P_INHIBIT_CYCLES = 5000
) (
    input  logic         i_ps2_clk,
    input  logic         i_ps2_data,
    input  logic         i_send_valid,
    input  logic [ 7: 0] i_send_byte,
    output logic         o_send_ready,
    output logic         o_clk_drive_low,
    output logic         o_data_drive_low,
    output logic         o_command_strobe,
    output logic [ 7: 0] o_command,
    output logic         o_frame_error,
    input  logic         clk,
    input  logic         rst_n
);

    ps2_keyboard_model #(
        .P_HALF_CYCLES    (P_HALF_CYCLES),
        .P_INHIBIT_CYCLES (P_INHIBIT_CYCLES),
        .P_IS_MOUSE       (1'b1)
    ) device (
        .i_ps2_clk        (i_ps2_clk),
        .i_ps2_data       (i_ps2_data),
        .i_send_valid     (i_send_valid),
        .i_send_byte      (i_send_byte),
        .o_send_ready     (o_send_ready),
        .o_clk_drive_low  (o_clk_drive_low),
        .o_data_drive_low (o_data_drive_low),
        .o_command_strobe (o_command_strobe),
        .o_command        (o_command),
        .o_frame_error    (o_frame_error),
        .clk              (clk),
        .rst_n            (rst_n)
    );

endmodule
`endif
