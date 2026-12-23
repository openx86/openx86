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
//  File        : vga_text_intense.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : vga_text_intense module
// ----------------------------------------------------------------------------
//  Module Overview:
//  VGA intense (CGA-compatible) text-mode renderer supporting 80x25
//  characters with a brightened foreground palette.
// ============================================================================

// VGA intense/dim text mode (CGA-compatible mode)
// Supports 80x25 characters using the dim/intense palette
// Attribute byte format: [7: blink][6:4 background][3:0 foreground]
// In this mode the foreground uses lighter tones while the background stays standard

module vga_text_intense (
    // =========================
    // VRAM read interface (text mode: 80x25 = 2000 chars = 4000 bytes)
    // =========================
    output logic [12: 0]          vram_rd_addr,
    input  logic [ 7: 0]           vram_char_data,
    input  logic [ 7: 0]           vram_attr_data,

    // =========================
    // font generator interface
    // =========================
    output logic [ 7: 0]          font_char_code,
    output logic [ 3: 0]          font_row_index,
    input  logic [ 7: 0]           font_data,

    // =========================
    // VGA output
    // =========================
    output logic [ 3: 0]          vga_r,
    output logic [ 3: 0]          vga_g,
    output logic [ 3: 0]          vga_b,

    // =========================
    // timing input
    // =========================
    input  logic [$clog2(800)-1: 0] h_count,
    input  logic [$clog2(525)-1: 0] v_count,
    input  logic                   video_active,

    // =========================
    // clock and reset
    // =========================
    input  logic                   rst_n,
    input  logic                   clk
);

    // ============================================================
    // text mode parameters
    // ============================================================
    localparam int TEXT_COLS = 80;
    localparam int TEXT_ROWS = 25;
    localparam int CHAR_WIDTH = 8;
    localparam int CHAR_HEIGHT = 16;

    // ============================================================
    // current character position
    // ============================================================
    logic [ 6: 0] char_col;
    logic [ 4: 0] char_row;
    logic [ 3: 0] char_pixel_x;
    logic [ 3: 0] char_pixel_y;

    assign char_col = h_count[ 9:  3];
    assign char_row = v_count[ 8:  4];
    assign char_pixel_x = {1'b0, h_count[ 2: 0]};
    assign char_pixel_y = v_count[ 3: 0];

    // ============================================================
    // character and attribute registers
    // ============================================================
    logic [ 7: 0] char_code_reg;
    logic [ 7: 0] attr_reg;
    logic [ 7: 0] font_data_reg;

    // ============================================================
    // attribute decode
    // ============================================================
    logic [ 2: 0] bg_color;
    logic [ 3: 0] fg_color;
    logic         pixel_on;

    assign bg_color = attr_reg[ 6:  4];
    assign fg_color = attr_reg[ 3: 0];
    assign pixel_on = font_data_reg[7 - char_pixel_x[ 2: 0]];

    // ============================================================
    // VRAM address calculation: address = (char_row * 80 + char_col) * 2
    // ============================================================
    assign vram_rd_addr = {char_row, 7'h00} + {5'h00, char_col, 1'b0};

    // ============================================================
    // font generator interface
    // ============================================================
    assign font_char_code = char_code_reg;
    assign font_row_index = char_pixel_y;

    // ============================================================
    // first stage pipeline: latch character or attribute based on vram_rd_addr odd/even under video_active
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_char_attr_latch
        if (~rst_n) begin
            char_code_reg <= '0;
            attr_reg <= '0;
        end else begin
            if (video_active) begin
                if (vram_rd_addr[0] == 1'b0) begin
                    char_code_reg <= vram_char_data;
                end else begin
                    attr_reg <= vram_attr_data;
                end
            end
        end
    end

    // Stage 2 pipeline: latch font ROM output for pixel coloring
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            font_data_reg <= '0;
        end else begin
            if (video_active) begin
                font_data_reg <= font_data;
            end
        end
    end

    // Select foreground/background by pixel_on (intense foreground palette)
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end else begin
            if (video_active) begin
                if (pixel_on) begin
                    // Foreground: 16-color dim/intense palette
                    unique case (fg_color)
                        4'h0: begin vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0; end  // black
                        4'h1: begin vga_r <= 4'h5; vga_g <= 4'h5; vga_b <= 4'hA; end  // dim blue
                        4'h2: begin vga_r <= 4'h5; vga_g <= 4'hA; vga_b <= 4'h5; end  // dim green
                        4'h3: begin vga_r <= 4'h5; vga_g <= 4'hA; vga_b <= 4'hA; end  // dim cyan
                        4'h4: begin vga_r <= 4'hA; vga_g <= 4'h5; vga_b <= 4'h5; end  // dim red
                        4'h5: begin vga_r <= 4'hA; vga_g <= 4'h5; vga_b <= 4'hA; end  // dim magenta
                        4'h6: begin vga_r <= 4'hA; vga_g <= 4'h8; vga_b <= 4'h5; end  // dim brown
                        4'h7: begin vga_r <= 4'hC; vga_g <= 4'hC; vga_b <= 4'hC; end  // lighter gray
                        4'h8: begin vga_r <= 4'h8; vga_g <= 4'h8; vga_b <= 4'h8; end  // medium gray
                        4'h9: begin vga_r <= 4'h8; vga_g <= 4'h8; vga_b <= 4'hD; end  // dim light blue
                        4'hA: begin vga_r <= 4'h8; vga_g <= 4'hD; vga_b <= 4'h8; end  // dim light green
                        4'hB: begin vga_r <= 4'h8; vga_g <= 4'hD; vga_b <= 4'hD; end  // dim light cyan
                        4'hC: begin vga_r <= 4'hD; vga_g <= 4'h8; vga_b <= 4'h8; end  // dim light red
                        4'hD: begin vga_r <= 4'hD; vga_g <= 4'h8; vga_b <= 4'hD; end  // dim light magenta
                        4'hE: begin vga_r <= 4'hD; vga_g <= 4'hD; vga_b <= 4'h8; end  // dim yellow
                        4'hF: begin vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'hF; end  // white
                    endcase
                end else begin
                    // Background: standard 8 colors
                    unique case (bg_color)
                        3'h0: begin vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0; end  // black
                        3'h1: begin vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'hA; end  // blue
                        3'h2: begin vga_r <= 4'h0; vga_g <= 4'hA; vga_b <= 4'h0; end  // green
                        3'h3: begin vga_r <= 4'h0; vga_g <= 4'hA; vga_b <= 4'hA; end  // cyan
                        3'h4: begin vga_r <= 4'hA; vga_g <= 4'h0; vga_b <= 4'h0; end  // red
                        3'h5: begin vga_r <= 4'hA; vga_g <= 4'h0; vga_b <= 4'hA; end  // magenta
                        3'h6: begin vga_r <= 4'hA; vga_g <= 4'h5; vga_b <= 4'h0; end  // brown
                        3'h7: begin vga_r <= 4'hA; vga_g <= 4'hA; vga_b <= 4'hA; end  // light gray
                    endcase
                end
            end else begin
                vga_r <= 4'h0;
                vga_g <= 4'h0;
                vga_b <= 4'h0;
            end
        end
    end

endmodule
