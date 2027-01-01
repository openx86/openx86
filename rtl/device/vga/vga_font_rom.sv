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
//  File       : vga_font_rom.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA character generator ROM providing 8x16 glyph rows for 256 characters.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_char_code and i_row_index.
//
//  The output interface includes o_font_data.
//
//  Continuous assignments include font_addr = {i_char_code, i_row_index}.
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
    input  logic [7: 0] i_char_code, // Char code
    input  logic [3: 0] i_row_index, // Row index
    output logic [7: 0] o_font_data, // Font data
    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    // ============================================================
    // font linear address: {char, row}
    // ============================================================
    logic [11: 0] font_addr;

    assign font_addr = {i_char_code, i_row_index};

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
        .o_rdata ( o_font_data  ),
        .clk     ( clk        ),
        .rst_n   ( rst_n      )
    );

endmodule
