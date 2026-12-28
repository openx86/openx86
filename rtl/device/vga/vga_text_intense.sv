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
//  File   : vga_text_intense.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  VGA intense (CGA-compatible) text-mode renderer supporting 80x25 characters
//  with a brightened foreground palette.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes vram_char_data, vram_attr_data, font_data,
//  h_count, v_count and video_active.
//
//  The output interface includes vram_rd_addr, font_char_code, font_row_index,
//  vga_r, vga_g and vga_b.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates char_code_reg and attr_reg.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates font_data_reg.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates palette_valid.
//
//  Continuous assignments include char_col = h_count[ 9: 3]; char_row =
//  v_count[ 8: 4]; char_pixel_x = {1'b0, h_count[ 2: 0]}; char_pixel_y =
//  v_count[ 3: 0]; bg_color = attr_reg[ 6: 4].
//
//  Clocked updates include char_code_reg <= vram_char_data; attr_reg <=
//  vram_attr_data; font_data_reg <= font_data.
//
//  The module instantiates single_port_rom (u_palette).
// ============================================================================

// VGA intense/dim text mode (CGA-compatible mode)
// Supports 80x25 characters using the dim/intense palette
// Attribute byte format: [7: blink][6:4 background][3:0 foreground]
// In this mode the foreground uses lighter tones while the background stays standard

module vga_text_intense (
    // =========================
    // VRAM read interface (text mode: 80x25 = 2000 chars = 4000 bytes)
    // =========================
    output logic [12: 0]            vram_rd_addr,
    input  logic [7: 0]             vram_char_data,
    input  logic [7: 0]             vram_attr_data,

    // =========================
    // font generator interface
    // =========================
    output logic [7: 0]             font_char_code,
    output logic [3: 0]             font_row_index,
    input  logic [7: 0]             font_data,

    // =========================
    // VGA output
    // =========================
    output logic [3: 0]             vga_r,
    output logic [3: 0]             vga_g,
    output logic [3: 0]             vga_b,

    // =========================
    // timing input
    // =========================
    input  logic [$clog2(800)-1: 0] h_count,
    input  logic [$clog2(525)-1: 0] v_count,
    input  logic                    video_active,

    // =========================
    // clock and reset
    // =========================
    input  logic                    clk,
    input  logic                    rst_n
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
    assign vram_rd_addr = (13'(char_row) << 7) + (13'(char_row) << 5) +
                          (13'(char_col) << 1);

    // ============================================================
    // font generator interface
    // ============================================================
    assign font_char_code = char_code_reg;
    assign font_row_index = char_pixel_y;

    // ============================================================
    // Latch the character and its attribute together while video is active.
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_char_attr_latch
        if (~rst_n) begin
            char_code_reg <= '0;
            attr_reg <= '0;
        end else begin
            if (video_active) begin
                char_code_reg <= vram_char_data;
                attr_reg      <= vram_attr_data;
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

    logic [ 4: 0] palette_addr;
    logic [11: 0] palette_rgb;
    logic         palette_valid;
    assign palette_addr = !video_active ? 5'd0 :
                          pixel_on ? {1'b1, fg_color} : {2'b00, bg_color[2: 0]};
    assign {vga_r, vga_g, vga_b} = palette_valid ? palette_rgb : 12'd0;

    single_port_rom #(
        .P_DATA_WIDTH (12),
        .P_ADDR_WIDTH (5),
        .P_INIT_FILE  ("rtl/device/vga/vga_cga_palette.hex")
    ) u_palette (
        .i_addr  (palette_addr),
        .o_rdata (palette_rgb),
        .clk     (clk),
        .rst_n   (rst_n)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            palette_valid <= 1'b0;
        else
            palette_valid <= 1'b1;
    end

endmodule
