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
//  File        : vga_text_intense_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify text addressing, palette, and pipeline behavior.
// ============================================================================

`timescale 1ns/1ps
module vga_text_intense_tb;
    localparam logic [11: 0] LP_FG [16] = '{12'h000, 12'h55a, 12'h5a5, 12'h5aa, 12'ha55, 12'ha5a, 12'ha85, 12'hccc, 12'h888, 12'h88d, 12'h8d8, 12'h8dd, 12'hd88, 12'hd8d, 12'hdd8, 12'hfff};
    localparam logic [11: 0] LP_BG [8] = '{12'h000, 12'h00a, 12'h0a0, 12'h0aa, 12'ha00, 12'ha0a, 12'ha50, 12'haaa};
    logic          clk;
    logic          rst_n;
    logic [12: 0]  vram_rd_addr;
    logic [ 7: 0]  vram_char_data;
    logic [ 7: 0]  vram_attr_data;
    logic [ 7: 0]  font_char_code;
    logic [ 3: 0]  font_row_index;
    logic [ 7: 0]  font_data;
    logic [ 3: 0]  vga_r;
    logic [ 3: 0]  vga_g;
    logic [ 3: 0]  vga_b;
    logic [ 9: 0]  h_count;
    logic [ 9: 0]  v_count;
    logic          video_active;
    vga_text_intense dut (
        .vram_rd_addr   (vram_rd_addr),
        .vram_char_data (vram_char_data),
        .vram_attr_data (vram_attr_data),
        .font_char_code (font_char_code),
        .font_row_index (font_row_index),
        .font_data      (font_data),
        .vga_r          (vga_r),
        .vga_g          (vga_g),
        .vga_b          (vga_b),
        .h_count        (h_count),
        .v_count        (v_count),
        .video_active   (video_active),
        .clk            (clk),
        .rst_n          (rst_n)
    );
    always #5 clk = ~clk;
    task automatic check_rgb(input logic [11: 0] expected);
        if ({vga_r, vga_g, vga_b} !== expected)
            $fatal(1, "vga_text_intense RGB mismatch: got %h expected %h", {vga_r, vga_g, vga_b}, expected);
    endtask
    initial begin
        clk            = 1'b0;
        rst_n          = 1'b0;
        h_count        = 10'd0;
        v_count        = 10'd0;
        video_active   = 1'b0;
        vram_char_data = 8'h41;
        vram_attr_data = 8'h00;
        font_data      = 8'h00;
        repeat (2) @(negedge clk);
        check_rgb(12'h000);
        rst_n = 1'b1;
        for (int row = 0; row < 30; row++) begin
            for (int col = 0; col < 80; col++) begin
                h_count = 10'(col * 8);
                v_count = 10'(row * 16 + row % 16);
                #1;
                if (vram_rd_addr !== 13'((row * 80 + col) * 2) ||
                    font_row_index !== 4'(row % 16))
                    $fatal(1, "vga_text_intense address mismatch at row %0d col %0d", row, col);
            end
        end
        @(negedge clk);
        video_active = 1'b1;
        h_count = 10'd0;
        v_count = 10'd0;
        font_data = 8'h80;
        for (int fg = 0; fg < 16; fg++) begin
            vram_attr_data = {4'h0, 4'(fg)};
            repeat (3) @(negedge clk);
            check_rgb(LP_FG[fg]);
            if (font_char_code !== vram_char_data)
                $fatal(1, "vga_text_intense character latch mismatch");
        end
        h_count = 10'd1;
        for (int bg = 0; bg < 8; bg++) begin
            vram_attr_data = {1'b0, 3'(bg), 4'hF};
            repeat (3) @(negedge clk);
            check_rgb(LP_BG[bg]);
        end
        vram_attr_data = 8'h0F;
        h_count = 10'd0;
        repeat (3) @(negedge clk);
        for (int pixel = 0; pixel < 8; pixel++) begin
            h_count = 10'(pixel);
            @(negedge clk);
            check_rgb(pixel == 0 ? 12'hFFF : 12'h000);
        end
        video_active = 1'b0;
        @(negedge clk);
        check_rgb(12'h000);
        rst_n = 1'b0;
        #1;
        check_rgb(12'h000);
        $display("PASS vga_text_intense_tb");
        $finish;
    end
endmodule
