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
//  File        : emu_vga_recorder.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Reusable VGA pixel-stream recorder for emulator testbenches
// ============================================================================
//  Module Overview:
//  Samples a qualified RGB444 pixel stream, rebuilds complete frames, and on
//  every frame-end pulse compares the new frame with the previously saved one.
//  The first frame and every changed frame are written as hex dumps to
//  <EMU_RUN_DIR>/frames/vga_XXXX.hex; frames.log receives one TAB-separated
//  line per completed frame:
//    FRAME <no> <end_cycle> <changed|unchanged> <file|-> <hsync_falls>
//          <vsync_falls> <pixels> <period_cycles>
//  This module is a simulation-side recorder, not synthesizable RTL.
// ============================================================================

module emu_vga_recorder #(
    parameter int P_FRAME_W = 640,
    parameter int P_FRAME_H = 480
) (
    // Pixel stream from the VGA source (qualified by i_pix_valid)
    input  logic         i_pix_valid,
    input  logic [9: 0]  i_pix_x,
    input  logic [9: 0]  i_pix_y,
    input  logic [3: 0]  i_pix_r,
    input  logic [3: 0]  i_pix_g,
    input  logic [3: 0]  i_pix_b,
    // Frame boundary pulse and raw sync pins (for timing telemetry)
    input  logic         i_frame_end,
    input  logic         i_hsync,
    input  logic         i_vsync,
    // Status counters for testbench flow control
    output logic [31: 0] o_completed_frames,
    output logic [31: 0] o_saved_frames,
    // Clock and reset
    input  logic         clk,
    input  logic         rst_n
);

    localparam int LP_PIXELS = P_FRAME_W * P_FRAME_H;

    logic [11: 0] r_frame_buf [0: LP_PIXELS - 1];
    logic [11: 0] r_saved_buf [0: LP_PIXELS - 1];
    int unsigned  r_pix_count;
    int unsigned  r_cycle;
    int unsigned  r_frame_count;
    int unsigned  r_saved_count;
    int unsigned  r_last_end_cycle;
    int unsigned  r_hsync_falls;
    int unsigned  r_vsync_falls;
    logic         r_prev_hsync;
    logic         r_prev_vsync;
    string        r_run_dir;
    integer       r_log_fd;
    bit           r_enabled;

    assign o_completed_frames = r_frame_count;
    assign o_saved_frames     = r_saved_count;

    // Functional block: Resolve the run directory and open frames.log before reset release.
    initial begin
        r_enabled = $value$plusargs("EMU_RUN_DIR=%s", r_run_dir);
        r_log_fd = 0;
        if (r_enabled)
            r_log_fd = $fopen({r_run_dir, "/frames.log"}, "w");
        if (r_enabled && r_log_fd == 0) begin
            $display("emulator_vga: FAIL cannot open %s/frames.log", r_run_dir);
            $finish;
        end
    end

    // Functional block: Sample pixels, count sync pulses and finalize changed frames.
    always @(posedge clk or negedge rst_n) begin : proc_capture
        int          idx;
        bit          changed;
        int unsigned period;
        string       fname;
        if (r_enabled && !rst_n) begin
            for (int i = 0; i < LP_PIXELS; i++) begin
                r_frame_buf[i] = 12'h000;
                r_saved_buf[i] = 12'h000;
            end
            r_pix_count      = 0;
            r_cycle          = 0;
            r_frame_count    = 0;
            r_saved_count    = 0;
            r_last_end_cycle = 0;
            r_hsync_falls    = 0;
            r_vsync_falls    = 0;
            r_prev_hsync     = 1'b1;
            r_prev_vsync     = 1'b1;
        end else if (r_enabled) begin
            r_cycle = r_cycle + 1;
            if (r_prev_hsync && !i_hsync)
                r_hsync_falls = r_hsync_falls + 1;
            if (r_prev_vsync && !i_vsync)
                r_vsync_falls = r_vsync_falls + 1;
            r_prev_hsync = i_hsync;
            r_prev_vsync = i_vsync;
            if (i_pix_valid &&
                (int'(i_pix_x) < P_FRAME_W) && (int'(i_pix_y) < P_FRAME_H)) begin
                idx = int'(i_pix_y) * P_FRAME_W + int'(i_pix_x);
                r_frame_buf[idx] = {i_pix_r, i_pix_g, i_pix_b};
                r_pix_count      = r_pix_count + 1;
            end
            if (i_frame_end) begin
                period = r_cycle - r_last_end_cycle;
                r_last_end_cycle = r_cycle;
                changed = (r_saved_count == 0);
                if (!changed) begin
                    for (int i = 0; i < LP_PIXELS; i++) begin
                        if (r_frame_buf[i] != r_saved_buf[i]) begin
                            changed = 1'b1;
                            break;
                        end
                    end
                end
                fname = "-";
                if (changed) begin
                    for (int i = 0; i < LP_PIXELS; i++)
                        r_saved_buf[i] = r_frame_buf[i];
                    fname = $sformatf("%s/frames/vga_%04d.hex", r_run_dir, r_saved_count);
                    $writememh(fname, r_frame_buf);
                    r_saved_count = r_saved_count + 1;
                end
                $fdisplay(r_log_fd,
                          "FRAME\t%0d\t%0d\t%s\t%s\t%0d\t%0d\t%0d\t%0d",
                          r_frame_count, r_cycle, changed ? "changed" : "unchanged",
                          fname, r_hsync_falls, r_vsync_falls, r_pix_count, period);
                $fflush(r_log_fd);
                $display("emulator_vga: frame %0d end_cycle=%0d %s pixels=%0d period=%0d -> %s",
                         r_frame_count, r_cycle, changed ? "changed" : "unchanged",
                         r_pix_count, period, fname);
                r_frame_count = r_frame_count + 1;
                r_hsync_falls = 0;
                r_vsync_falls = 0;
                r_pix_count   = 0;
            end
        end
    end

endmodule
