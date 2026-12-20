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
//  File        : vga_font_rom.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : vga_font_rom module
// ----------------------------------------------------------------------------
//  Module Overview:
//  VGA character generator ROM providing 8x16 glyph rows for 256 characters.
// ============================================================================

// VGA 字符生成器（Font ROM）
// 支持 8x16 字符点阵，256 个字符（ASCII + 扩展字符）
// 每个字符 16 字节（16 行 x 1 字节/行）
//
// 字体数据：仿真时在 testbench 中对 font_rom_inst.rom 做 $readmemh 等初始化。

module vga_font_rom (
    // =========================
    // font lookup interface
    // =========================
    input  logic [ 7: 0]  char_code,
    input  logic [ 3: 0]  row_index,
    output logic [ 7: 0] font_data,

    // =========================
    // clock and reset
    // =========================
    input  logic          rst_n,
    input  logic          clk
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
        .P_DEPTH      ( 4096   )
    ) font_rom_inst (
        .i_addr  ( font_addr  ),
        .o_rdata ( font_data  ),
        .clk     ( clk        ),
        .rst_n   ( rst_n      )
    );

endmodule
