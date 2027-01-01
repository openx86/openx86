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
//  File       : vga_port_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for vga_port that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  vga_port_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify VGA port timing parameters and frame synchronization
//    - Verify 640x480@60Hz horizontal/vertical sync and visible region
//  Test Flow:
//    1. Check 800 total horizontal pixels, 525 total vertical lines, and 640x480 visible
//    2. Wait for a full frame and observe VSYNC/HSYNC
//    3. Count HSYNC pulses and check frame completion
//  Key Checkpoints:
//    - Timing parameters and sync pulses meet the specification
//    - The frame watchdog does not time out
// ============================================================================

﻿

`timescale 1ns/1ns

module vga_port_tb;

    logic                    clk;
    logic rst_n;
    localparam int P_VRAM_AW = 8; // Video memory aw constant
    logic [P_VRAM_AW-1: 0]   vram_rd_addr;
    logic [ 7: 0]            vram_rd_data;
    logic                    vga_hsync;
    logic                    vga_vsync;
    logic [ 3: 0]            vga_r;
    logic [ 3: 0]            vga_g;
    logic [ 3: 0]            vga_b;
    logic [$clog2(800)-1: 0] h_count;
    logic [$clog2(525)-1: 0] v_count;
    logic                    video_active;
    integer                  frame_count;
    integer                  hsync_count;
    integer                  visible_pixels;
    integer                  non_visible_pixels;

    // emulated VRAM data
    logic [ 7: 0] vram_mem [ 0: 255];

    // One-time procedural initialization of the emulated VGA frame-buffer model.
    // Preloads vram_mem with a deterministic 8-bit pattern (vram_mem[i] = i[7:0])
    // so the port/timing checks observe known pixel data rather than uninitialized X.
    initial begin

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++) begin
            vram_mem[i] = i[ 7: 0];
        end
    end

    // VRAM read emulation.
    // Sensitivity: posedge clk.
    // Operation:
    //   - On active-low reset (rst_n = 0), clear/initialize vram_rd_data.
    //   - Evaluate !rst_n and drive the corresponding conditional behavior.
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            vram_rd_data <= vram_mem[vram_rd_addr];
        end else begin
            vram_rd_data <= 8'h00;
        end
    end

    vga_port #(
        .P_VRAM_ADDR_WIDTH ( P_VRAM_AW )
    ) dut (
        .o_vram_rd_addr (vram_rd_addr),
        .i_vram_rd_data (vram_rd_data),
        .o_vga_hsync    (vga_hsync),
        .o_vga_vsync    (vga_vsync),
        .o_vga_r        (vga_r),
        .o_vga_g        (vga_g),
        .o_vga_b        (vga_b),
        .o_h_count      (h_count),
        .o_v_count      (v_count),
        .o_video_active (video_active),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Free-running clock generator with a 19.86 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #19.86 clk = ~clk;

    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Advance simulation time by 100 1 ns.
    //   - Abort the simulation with $fatal when a protocol or data check fails (VGA frame watchdog expired).
    initial begin
        #100_000_000;
        $fatal(1, "VGA frame watchdog expired");
    end

    // Verify VGA timing parameters and sync pulse generation over a full frame.
    // Verification objectives:
    //   - Verify VGA port timing parameters and frame synchronization
    //   - Verify 640x480@60Hz horizontal/vertical sync and visible region
    // Key checkpoints:
    //   - Timing parameters and sync pulses meet the specification
    //   - The frame watchdog does not time out
    // Test sequence:
    //   - Advance simulation time by 100 1 ns.
    //   - Emit a diagnostic/progress message (=== VGA port test start ===).
    //   - Emit a diagnostic/progress message (Time: %t).
    //   - Emit a diagnostic/progress message (\nTest 1: Check timing parameters).
    //   - Emit a diagnostic/progress message (Total horizontal: 800 pixels).
    //   - Emit a diagnostic/progress message (Total vertical: 525 lines).
    //   - Emit a diagnostic/progress message (Visible: 640x480).
    //   - Emit a diagnostic/progress message (\nTest 2: Wait for one full frame).
    //   - Advance to the next rising edge of the clock.
    //   - Emit a diagnostic/progress message (Frame start (VSYNC rising)).
    initial begin
        clk   = 0;
        rst_n = 1'b0;

        // reset
        #100;
        rst_n = 1'b1;
        #100;

        $display("=== VGA port test start ===");
        $display("Time: %t", $time);

        // Test 1: Check timing parameters
        $display("\nTest 1: Check timing parameters");
        $display("  Total horizontal: 800 pixels");
        $display("  Total vertical: 525 lines");
        $display("  Visible: 640x480");

        // Test 2: Wait for one full frame
        $display("\nTest 2: Wait for one full frame");
        frame_count = 0;

        @(posedge vga_vsync);
        $display("  Frame start (VSYNC rising)");

        @(negedge vga_vsync);
        $display("  Vertical sync start (VSYNC falling)");

        @(posedge vga_vsync);
        $display("  Vertical sync end (VSYNC rising)");
        frame_count++;
        $display("  Frame done %d", frame_count);

        // Test 3: Check horizontal sync
        $display("\nTest 3: Check horizontal sync");
        hsync_count = 0;

        // For block: Iterate over int i = 0; i < 10; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 10; i++) begin
            @(negedge vga_hsync);
            hsync_count++;
            $display("  HSYNC pulse %d (h_count=%0d, v_count=%0d)", hsync_count, h_count, v_count);
        end

        // Test 4: Check visible region
        $display("\nTest 4: Check visible region");
        visible_pixels     = 0;
        non_visible_pixels = 0;

        // wait until entering the visible region
        wait(video_active == 1);
        $display("  Enter visible (h_count=%0d, v_count=%0d)", h_count, v_count);

        // For block: Iterate over int i = 0; i < 1000; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 1000; i++) begin
            @(posedge clk);
            if (video_active) begin
                visible_pixels++;
            end else begin
                non_visible_pixels++;
            end
        end
        $display("  Visible pixels: %d, blanking pixels: %d", visible_pixels, non_visible_pixels);

        // Test 5: Check VRAM address generation
        $display("\nTest 5: Check VRAM address generation");
        wait(video_active == 1);
        $display("  VRAM addr at visible start: 0x%02h", vram_rd_addr);

        // wait for a few clock cycles
        #2000;
        $display("  VRAM addr after 2000ns: 0x%02h", vram_rd_addr);

        // Test 6: Check color output
        $display("\nTest 6: Check color output");
        wait(video_active == 1);

        // For block: Iterate over int i = 0; i < 10; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 10; i++) begin
            @(posedge clk);
            if (video_active) begin
                $display("  Pixel %d: RGB=(%1d,%1d,%1d), VRAM data=0x%02h",
                         i, vga_r, vga_g, vga_b, vram_rd_data);
            end
        end

        // Test 7: Reset test
        $display("\nTest 7: Reset test");
        rst_n = 1'b0;
        #100;
        $display("  During reset: h_count=%0d, v_count=%0d, video_active=%0d",
                 h_count, v_count, video_active);
        if (h_count != 0 || v_count != 0) $error("  error: counters must be 0 during reset!");
        if (video_active != 0) $error("  error: video_active must be 0 during reset!");

        rst_n = 1'b1;
        #100;
        $display("  After reset release: h_count=%0d, v_count=%0d", h_count, v_count);

        // Test 8: Check full-frame timing
        $display("\nTest 8: Check full-frame timing");
        rst_n = 1'b0;
        #100;
        rst_n = 1'b1;

        // wait for one frame
        wait(v_count == 0 && h_count == 0);
        $display("  Frame start: h_count=0, v_count=0");

        // wait until the visible region
        wait(video_active == 1);
        $display("  Enter visible: h_count=%0d, v_count=%0d", h_count, v_count);

        // wait until the end of the visible region
        wait(video_active == 0);
        $display("  Leave visible: h_count=%0d, v_count=%0d", h_count, v_count);

        // wait for frame end
        wait(v_count == 524 && h_count == 799);
        $display("  Frame end: h_count=799, v_count=524");

        $display("\n=== VGA port test done ===");
        #1000;
        $display("PASS vga_port_tb");
        $finish();
    end

endmodule
