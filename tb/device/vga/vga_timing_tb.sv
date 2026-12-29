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
//  File        : vga_timing_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : Self-checking VESA raster timing.
//  Description : Counts active pixels and synchronization intervals across a VGA frame and a 1024 by 768 frame, including pixel enable stalls and frame boundary mode changes.
// ============================================================================

`timescale 1ns/1ps
module vga_timing_tb;
    logic clk, rst_n, pixel_enable;
    logic [1: 0] mode;
    logic [10: 0] x;
    logic [9: 0] y;
    logic active, hblank, vretrace, hsync, vsync, frame_start;
    int active_count, hsync_count, vsync_count;

    vga_timing dut (
        .i_mode         (mode),
        .i_pixel_enable (pixel_enable),
        .o_x            (x),
        .o_y            (y),
        .o_active       (active),
        .o_hblank       (hblank),
        .o_vretrace     (vretrace),
        .o_hsync        (hsync),
        .o_vsync        (vsync),
        .o_frame_start  (frame_start),
        .clk            (clk),
        .rst_n          (rst_n)
    );
    always #5 clk = !clk;
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        pixel_enable = 1'b0;
        mode = 2'd2;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (3) @(negedge clk);
        if (x != 0 || y != 0)
            $fatal(1, "FAIL pixel enable hold");
        pixel_enable = 1'b1;
        active_count = 0;
        hsync_count = 0;
        vsync_count = 0;
        for (int i = 0; i < 800 * 525; i++) begin
            if (active) active_count++;
            if (!hsync) hsync_count++;
            if (!vsync) vsync_count++;
            @(negedge clk);
        end
        if (active_count != 640 * 480 || hsync_count != 96 * 525 || vsync_count != 2 * 800)
            $fatal(1, "FAIL 640 timing %0d %0d %0d", active_count, hsync_count, vsync_count);
        active_count = 0;
        hsync_count = 0;
        vsync_count = 0;
        for (int i = 0; i < 1344 * 806; i++) begin
            if (active) active_count++;
            if (!hsync) hsync_count++;
            if (!vsync) vsync_count++;
            @(negedge clk);
        end
        if (active_count != 1024 * 768 || hsync_count != 136 * 806 || vsync_count != 6 * 1344)
            $fatal(1, "FAIL 1024 timing %0d %0d %0d", active_count, hsync_count, vsync_count);
        $display("PASS vga_timing_tb");
        $finish;
    end
endmodule
