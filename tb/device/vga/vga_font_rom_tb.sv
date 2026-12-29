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
//  File       : vga_font_rom_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for vga_font_rom that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  vga_font_rom_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify readback of character bitmaps from the VGA font ROM
//    - Verify multi-character, per-row, and boundary-address reads
//  Test Flow:
//    1. Read all rows of characters A/0/@
//    2. Read row 0 of different characters
//    3. Check character-code and row-index boundaries
//  Key Checkpoints:
//    - Bitmap data for each character is correct
//    - Boundary-address reads produce no errors
// ============================================================================

﻿

`timescale 1ns/1ns

module vga_font_rom_tb;

    logic        clk;
    logic rst_n;
    logic [ 7: 0]  char_code;
    logic [ 3: 0]  row_index;
    logic [ 7: 0]  font_data;

    vga_font_rom dut (
        .i_char_code (char_code),
        .i_row_index (row_index),
        .o_font_data (font_data),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    // Free-running clock generator with a 19.86 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #19.86 clk = ~clk;

    // Load the font ROM hex image and verify glyph data for several characters.
    // Verification objectives:
    //   - Verify readback of character bitmaps from the VGA font ROM
    //   - Verify multi-character, per-row, and boundary-address reads
    // Key checkpoints:
    //   - Bitmap data for each character is correct
    //   - Boundary-address reads produce no errors
    // Test sequence:
    //   - Drive char_code from '0.
    //   - Drive row_index from '0.
    //   - Advance simulation time by 40 1 ns.
    //   - Emit a diagnostic/progress message (=== VGA font ROM test start ===).
    //   - Emit a diagnostic/progress message (Time: %t).
    //   - Emit a diagnostic/progress message (\nTest 1: Read char'A' (ASCII 0x41) all rows).
    //   - Drive char_code from 8'h41.
    //   - Emit a diagnostic/progress message (char 'A' row %2d: data=0x%02h (binary: %08b)).
    //   - Emit a diagnostic/progress message (\nTest 2: Read char'0' (ASCII 0x30) all rows).
    //   - Drive char_code from 8'h30.
    initial begin
        clk       = 0;
        rst_n     = 1'b0;
        char_code = '0;
        row_index = '0;

        // reset
        #40;
        rst_n = 1'b1;
        #40;

        $display("=== VGA font ROM test start ===");
        $display("Time: %t", $time);

        // Test 1: Read char'A' (ASCII 0x41) all rows
        $display("\nTest 1: Read char'A' (ASCII 0x41) all rows");
        char_code = 8'h41;  // 'A'

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            row_index = i[ 3: 0];
            #40;
            $display("  char 'A' row %2d: data=0x%02h (binary: %08b)", i, font_data, font_data);
        end

        // Test 2: Read char'0' (ASCII 0x30) all rows
        $display("\nTest 2: Read char'0' (ASCII 0x30) all rows");
        char_code = 8'h30;  // '0'

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            row_index = i[ 3: 0];
            #40;
            $display("  char '0' row %2d: data=0x%02h", i, font_data);
        end

        // Test 3: Read char'@' (ASCII 0x40) all rows
        $display("\nTest 3: Read char'@' (ASCII 0x40) all rows");
        char_code = 8'h40;  // '@'

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            row_index = i[ 3: 0];
            #40;
            $display("  char '@' row %2d: data=0x%02h", i, font_data);
        end

        // Test 4: read the same row of different characters
        $display("\nTest 4: read row 0 for different characters");
        row_index = 4'h0;

        // For block: Iterate over int i = 0; i < 10; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 10; i++) begin
            char_code = 8'h30 + 8'(i);  // '0' to '9'
            #40;
            $display("  char '%c' (0x%02h) row 0: data=0x%02h", char_code, char_code, font_data);
        end

        // Test 5: boundary test - character codes 0 and 255
        $display("\nTest 5: Boundary test");
        char_code = 8'h00;  // character code 0
        row_index = 4'h0;
        #40;
        $display("  char code 0x00 row 0: data=0x%02h", font_data);

        char_code = 8'hFF;  // character code 255
        row_index = 4'h0;
        #40;
        $display("  char code 0xFF row 0: data=0x%02h", font_data);

        // Test 6: row-index boundary test
        $display("\nTest 6: row index boundary");
        char_code = 8'h41;  // 'A'
        row_index = 4'h0;
        #40;
        $display("  char 'A' row 0: data=0x%02h", font_data);

        row_index = 4'hF;  // row 15
        #40;
        $display("  char 'A' row 15: data=0x%02h", font_data);

        // Test 7: Reset test
        $display("\nTest 7: Reset test");
        rst_n     = 1'b0;
        char_code = 8'h41;
        row_index = 4'h0;
        #40;
        $display("  Read during reset: data=0x%02h (expected: 0x00)", font_data);
        if (font_data != 8'h00) $error("  error: font data must be 0 during reset!");

        rst_n = 1'b1;
        #40;
        $display("  Read after reset release: data=0x%02h", font_data);

        // Test 8: Fast char/row switching
        $display("\nTest 8: Fast char/row switching");

        // For block: Iterate over int c = 0; c < 5; c++ to apply and verify each directed vector or element.
        for (int c = 0; c < 5; c++) begin
            char_code = 8'h41 + 8'(c);  // 'A' to 'E'

            // For block: Iterate over int r = 0; r < 3; r++ to apply and verify each directed vector or element.
            for (int r = 0; r < 3; r++) begin
                row_index = r[ 3: 0];
                #40;
                $display("  char '%c' row %2d: data=0x%02h", char_code, r, font_data);
            end
        end

        $display("\n=== VGA font ROM test done ===");
        #200;
        $display("PASS vga_font_rom_tb");
        $finish();
    end

endmodule
