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
//  File   : vga_font_rom.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  VGA character generator ROM providing 8x16 glyph rows for 256 characters.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes char_code and row_index.
//
//  The output interface includes font_data.
//
//  Continuous assignments include font_addr = {char_code, row_index}.
//
//  The module instantiates single_port_rom (font_rom_inst).
// ============================================================================

// VGA character generator (font ROM)
// Supports 8x16 character glyphs for 256 characters (ASCII plus extended)
// 16 bytes per character (16 rows x 1 byte per row)
//
// Font data is loaded from the 8x16 glyph image.

module vga_font_rom (
    // =========================
    // font lookup interface
    // =========================
    input  logic [7: 0] char_code,
    input  logic [3: 0] row_index,
    output logic [7: 0] font_data,

    // =========================
    // clock and reset
    // =========================
    input  logic        rst_n,
    input  logic        clk
);

    // ============================================================
    // font linear address: {char, row}
    // ============================================================
    logic [11: 0] font_addr;

    assign font_addr = {char_code, row_index};

    // ============================================================
    // font ROM instance
    // ============================================================
    single_port_rom #(
        .P_DATA_WIDTH ( 8      ),
        .P_ADDR_WIDTH ( 12     ),
        .P_DEPTH      ( 4096   ),
        .P_INIT_FILE  ( "rtl/device/vga/vga_font_8x16.hex" )
    ) font_rom_inst (
        .i_addr  ( font_addr  ),
        .o_rdata ( font_data  ),
        .clk     ( clk        ),
        .rst_n   ( rst_n      )
    );

endmodule
