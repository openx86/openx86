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
//  File       : vga_graphics_adapter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for vga_graphics_adapter that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  vga_graphics_adapter_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify VGA graphics adapter register readback and mode 13h pixel output
//    - Verify sync signals and RGB zeroing during reset
//  Test Flow:
//    1. Read MISC and other registers and check readback
//    2. Wait for VSYNC/HSYNC falling edges to complete synchronization
//    3. Check the RGB value of the last pixel in mode 13h and the reset output
//  Key Checkpoints:
//    - Register readback and pixel output are correct
//    - RGB is zero during reset
// ============================================================================

`timescale 1ns/1ns

module vga_graphics_adapter_tb;

    logic         clk;
    logic         rst_n;
    logic         io_en_w;
    logic         io_en_r;
    logic [15: 0] io_addr;
    logic [ 7: 0] io_data_w;
    logic [ 7: 0] io_data_r;
    logic         mem_en_w;
    logic         mem_en_r;
    logic [19: 0] mem_addr;
    logic [ 7: 0] mem_data_w;
    logic [ 7: 0] mem_data_r;
    logic         vga_hsync;
    logic         vga_vsync;
    logic [ 3: 0] vga_r;
    logic [ 3: 0] vga_g;
    logic [ 3: 0] vga_b;
    int           fail_count;
    bit           saw_vsync_fall;
    bit           saw_hsync_fall;
    logic [ 7: 0] reference_font [0: 4095];

    vga_graphics_adapter dut (
        .i_io_en_w                        (io_en_w),
        .i_io_en_r                        (io_en_r),
        .i_io_addr                        (io_addr),
        .i_io_data_w                      (io_data_w),
        .o_io_data_r                      (io_data_r),
        .i_mem_en_w                       (mem_en_w),
        .i_mem_en_r                       (mem_en_r),
        .i_mem_addr                       (mem_addr),
        .i_mem_data_w                     (mem_data_w),
        .o_mem_data_r                     (mem_data_r),
        .o_vga_graphics_adapter_phy_hsync (vga_hsync),
        .o_vga_graphics_adapter_phy_vsync (vga_vsync),
        .o_vga_graphics_adapter_phy_r     (vga_r),
        .o_vga_graphics_adapter_phy_g     (vga_g),
        .o_vga_graphics_adapter_phy_b     (vga_b),
        .clk                              (clk),
        .rst_n                            (rst_n)
    );

    // Free-running clock generator with a 20 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #20 clk = ~clk;

    task automatic write_port(input logic [15: 0] addr, input logic [7: 0] data);
        @(negedge clk);
        io_en_w   = 1'b1;
        io_addr   = addr;
        io_data_w = data;
        @(negedge clk);
        io_en_w = 1'b0;
    endtask

    task automatic set_display_mode(input logic graphics, input logic chain4, input logic blink);
        write_port(16'h03CE, 8'h06);
        write_port(16'h03CF, {7'b0000000, graphics});
        write_port(16'h03C4, 8'h04);
        write_port(16'h03C5, {4'b0000, chain4, 3'b000});
        @(negedge clk);
        io_en_r = 1'b1;
        io_addr = 16'h03DA;
        @(negedge clk);
        io_en_r = 1'b0;
        write_port(16'h03C0, 8'h30);
        write_port(16'h03C0, {4'b0000, blink, 3'b000});
    endtask

    // Verify mode-13 palette readback and RGB expansion.
    // Verification objectives:
    //   - Verify VGA graphics adapter register readback and mode 13h pixel output
    //   - Verify sync signals and RGB zeroing during reset
    // Key checkpoints:
    //   - Register readback and pixel output are correct
    //   - RGB is zero during reset
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, io_en_w, io_en_r to their programmed values.
    //   - Drive io_addr from '0.
    //   - Drive io_data_w from '0.
    //   - Drive mem_addr from '0.
    //   - Drive mem_data_w from '0.
    //   - Drive the stimulus/control signals fail_count, saw_vsync_fall, saw_hsync_fall to their programmed values.
    //   - Wait for 4 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Emit a diagnostic/progress message (=== VGA graphics adapter test start ===).
    //   - Drive io_addr from 16'h03C2.
    initial begin
        $readmemh("rtl/device/vga/vga_font_8x16.hex", reference_font);
        clk            = 1'b0;
        rst_n          = 1'b0;
        io_en_w        = 1'b0;
        io_en_r        = 1'b0;
        io_addr        = '0;
        io_data_w      = '0;
        mem_en_w       = 1'b0;
        mem_en_r       = 1'b0;
        mem_addr       = '0;
        mem_data_w     = '0;
        fail_count     = 0;
        saw_vsync_fall = 1'b0;
        saw_hsync_fall = 1'b0;

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        $display("=== VGA graphics adapter test start ===");

        // Attribute writes must not change the display mode.
        write_port(16'h03C0, 8'h23);
        write_port(16'h03C0, 8'h17);
        if (dut.vga_mode != 2'b01)
            $fatal(1, "Attribute palette write changed text mode");
        // Status reads reset the attribute address/data flip-flop.
        write_port(16'h03C0, 8'h24);
        @(negedge clk);
        io_en_r = 1'b1;
        io_addr = 16'h03DA;
        @(negedge clk);
        io_en_r = 1'b0;
        write_port(16'h03C0, 8'h30);
        write_port(16'h03C0, 8'h08);
        if (dut.vga_mode != 2'b01 || !dut.display_enable)
            $fatal(1, "Attribute mode register was not restored");

        io_en_w   = 1'b1;
        io_addr   = 16'h03C2;
        io_data_w = 8'h01;
        @(posedge clk);
        io_en_w = 1'b0;

        io_en_r = 1'b1;
        io_addr = 16'h03C2;
        @(posedge clk);
        #1;
        if (io_data_r !== 8'h01) begin
            $display("FAIL MISC register read mismatch got=%h", io_data_r);
            fail_count++;
        end
        io_en_r = 1'b0;

        set_display_mode(1'b1, 1'b0, 1'b0);

        mem_en_w = 1'b1;

        // For block: Iterate over int i = 0; i < 4; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 4; i++) begin
            mem_addr   = i[19: 0];
            mem_data_w = 8'hAA + i[ 7: 0];
            @(posedge clk);
        end
        mem_en_w = 1'b0;

        set_display_mode(1'b0, 1'b0, 1'b1);

        mem_en_w   = 1'b1;
        mem_addr   = 20'h0;
        mem_data_w = 8'h41;
        @(posedge clk);
        mem_addr   = 20'h1;
        mem_data_w = 8'h0F;
        @(posedge clk);
        mem_en_w = 1'b0;

        // Fork block: Launch concurrent threads and wait for all branches to complete before continuing.
        fork
            begin
                @(negedge vga_vsync);
                saw_vsync_fall = 1'b1;
                @(negedge vga_hsync);
                saw_hsync_fall = 1'b1;
            end
            begin
                // One VGA frame is 800*525 clocks; allow ~2 frames then fail.
                repeat (900000) @(posedge clk);
                if (!saw_vsync_fall || !saw_hsync_fall) begin
                    $display("FAIL VGA sync timeout vsync_fall=%0d hsync_fall=%0d",
                             saw_vsync_fall, saw_hsync_fall);
                    fail_count++;
                end
            end
        join_any
        disable fork;

        // Mode 13h uses the entire 64,000-byte scanout, including its last pixel.
        @(negedge clk);
        mem_en_w   = 1'b1;
        mem_addr   = 20'd63999;
        mem_data_w = 8'hE3;
        set_display_mode(1'b1, 1'b1, 1'b0);
        mem_en_w = 1'b0;
        io_en_w  = 1'b0;
        repeat (420000) begin
            @(negedge clk);
            if (dut.v_count == 10'd199 && dut.h_count == 10'd321)
                break;
        end
        if (dut.v_count != 10'd199 || dut.h_count != 10'd321 ||
            {vga_r, vga_g, vga_b} !== 12'hE0F)
            $fatal(1, "FAIL mode 13h last pixel: row=%0d column=%0d RGB=%h%h%h",
                   dut.v_count, dut.h_count, vga_r, vga_g, vga_b);

        // Exercise text cells across row, column, and screen boundaries with
        // different foreground/background colors through the CPU VRAM port.
        @(negedge clk);
        set_display_mode(1'b0, 1'b0, 1'b1);
        for (int index = 0; index < 8; index++) begin
            mem_en_w = 1'b1;
            case (index)
                0: begin mem_addr = 20'h18000; mem_data_w = 8'h41; end
                1: begin mem_addr = 20'h18001; mem_data_w = 8'h07; end
                2: begin mem_addr = 20'h1809E; mem_data_w = 8'h5A; end
                3: begin mem_addr = 20'h1809F; mem_data_w = 8'h4E; end
                4: begin mem_addr = 20'h180A0; mem_data_w = 8'h30; end
                5: begin mem_addr = 20'h180A1; mem_data_w = 8'h1F; end
                6: begin mem_addr = 20'h18F9E; mem_data_w = 8'h51; end
                7: begin mem_addr = 20'h18F9F; mem_data_w = 8'h2C; end
                default: begin mem_addr = 20'h00000; mem_data_w = 8'h00; end
            endcase
            @(negedge clk);
        end
        mem_en_w = 1'b0;
        do @(negedge clk); while ((dut.h_count != 0) || (dut.v_count != 0));
        begin : check_text_frame
            int cell_index;
            int samples;
            int mismatches;
            logic [ 7: 0] character;
            logic [11: 0] foreground;
            logic [11: 0] background;
            logic [ 7: 0] row_bits;
            logic [11: 0] expected;
            samples = 0;
            mismatches = 0;
            repeat (420000) begin
                cell_index = (int'(dut.v_count) / 16) * 80 + (int'(dut.h_count) / 8);
                character = 8'h00;
                foreground = 12'h000;
                background = 12'h000;
                case (cell_index)
                    0: begin character = 8'h41; foreground = 12'hAAA; background = 12'h000; end
                    79: begin character = 8'h5A; foreground = 12'hFF5; background = 12'hA00; end
                    80: begin character = 8'h30; foreground = 12'hFFF; background = 12'h00A; end
                    1999: begin character = 8'h51; foreground = 12'hF55; background = 12'h0A0; end
                    default: begin end
                endcase
                if ((character != 8'h00) && (dut.h_count < 640) && (dut.v_count < 400)) begin
                    row_bits = reference_font[(int'(character) * 16) + int'(dut.v_count[3: 0])];
                    expected = row_bits[7 - dut.h_count[2: 0]] ? foreground : background;
                    if ({vga_r, vga_g, vga_b} !== expected) begin
                        if (mismatches < 5)
                            $display("VGA text mismatch cell_index=%0d x=%0d y=%0d got=%h%h%h expected=%h",
                                     cell_index, dut.h_count, dut.v_count, vga_r, vga_g, vga_b, expected);
                        mismatches++;
                    end
                    samples++;
                end
                @(negedge clk);
            end
            if ((samples != 4 * 8 * 16) || (mismatches != 0))
                $fatal(1, "VGA text pixels invalid: samples=%0d mismatches=%0d", samples, mismatches);
        end

        // Intense text mode keeps its distinct foreground palette.
        set_display_mode(1'b0, 1'b0, 1'b0);
        do @(negedge clk); while ((dut.h_count != 0) || (dut.v_count != 0));
        begin : check_intense_text
            int samples;
            logic [ 7: 0] row_bits;
            logic [11: 0] expected;
            samples = 0;
            repeat (16 * 800) begin
                if ((dut.h_count < 8) && (dut.v_count < 16)) begin
                    row_bits = reference_font[(8'h41 * 16) + int'(dut.v_count[3: 0])];
                    expected = row_bits[7 - dut.h_count[2: 0]] ? 12'hCCC : 12'h000;
                    if ({vga_r, vga_g, vga_b} !== expected)
                        $fatal(1, "Intense text pixel mismatch x=%0d y=%0d got=%h%h%h expected=%h",
                               dut.h_count, dut.v_count, vga_r, vga_g, vga_b, expected);
                    samples++;
                end
                @(negedge clk);
            end
            if (samples != 128)
                $fatal(1, "Intense text sample count=%0d", samples);
        end

        rst_n = 1'b0;
        @(posedge clk);
        #1;
        if ((vga_r !== 4'h0) || (vga_g !== 4'h0) || (vga_b !== 4'h0)) begin
            $display("FAIL RGB must be 0 during reset");
            fail_count++;
        end
        rst_n = 1'b1;
        @(posedge clk);

        if (fail_count == 0)
            $display("PASS vga_graphics_adapter");
        else
            $display("FAIL vga_graphics_adapter fail_count=%0d", fail_count);
        $finish;
    end

endmodule
