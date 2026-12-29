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
//  File       : vga_scanout_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking dual-clock framebuffer scanout.
// ----------------------------------------------------------------------------
//  Description:
//  A delayed memory model supplies a small framebuffer with unaligned
//  scanlines. The test checks RGB888, indexed pixels and underflow across
//  independent clocks.
// ============================================================================

`timescale 1ns/1ps
module vga_scanout_tb;
    logic mem_clk, pixel_clk, rst_n, enable, stall;
    logic [2: 0] format;
    logic [17: 0] pitch;
    logic [10: 0] x;
    logic [9: 0] y;
    logic line_start, active, mem_valid, mem_ready, pixel_valid, indexed, underflow;
    logic [31: 0] mem_addr, mem_data;
    logic [23: 0] rgb;
    logic [7: 0] index;
    logic [1: 0] delay_count;
    int frames, checked;
    logic [23: 0] expected_rgb;
    logic [7: 0] expected_index;
    logic expected_active, expected_indexed;
    int expected_frame;

    vga_scanout #(.P_MAX_WIDTH (8)) dut (
        .i_base          (32'd1),
        .i_pitch         (pitch),
        .i_width         (16'd7),
        .i_height        (16'd4),
        .i_format        (format),
        .i_enable        (enable),
        .o_mem_valid     (mem_valid),
        .o_mem_addr      (mem_addr),
        .i_mem_ready     (mem_ready),
        .i_mem_rdata     (mem_data),
        .i_x             (x),
        .i_y             (y),
        .i_line_start    (line_start),
        .i_active        (active),
        .o_rgb           (rgb),
        .o_index         (index),
        .o_indexed       (indexed),
        .o_pixel_valid   (pixel_valid),
        .o_underflow     (underflow),
        .i_mem_clk       (mem_clk),
        .i_mem_rst_n     (rst_n),
        .i_pixel_clk     (pixel_clk),
        .i_pixel_rst_n   (rst_n)
    );

    function automatic logic [7: 0] f_byte(input int addr);
        return 8'(addr * 13 + 7);
    endfunction
    assign mem_data = {f_byte(int'(mem_addr) + 3), f_byte(int'(mem_addr) + 2),
                       f_byte(int'(mem_addr) + 1), f_byte(int'(mem_addr))};
    assign mem_ready = mem_valid && delay_count == 2'd2 && !stall;
    assign line_start = x == 0;
    assign active = x < 7 && y < 4;
    always #3 mem_clk = !mem_clk;
    always #5 pixel_clk = !pixel_clk;

    always @(posedge mem_clk) begin
        if (!rst_n || !mem_valid || mem_ready)
            delay_count <= 2'd0;
        else if (delay_count != 2'd2)
            delay_count <= delay_count + 1'b1;
    end

    always @(posedge pixel_clk) begin
        if (!rst_n) begin
            x <= '0;
            y <= '0;
            frames <= 0;
            expected_active <= 1'b0;
            expected_frame <= 0;
        end else begin
            if (x == 63) begin
                x <= 0;
                if (y == 5) begin
                    y <= 0;
                    frames <= frames + 1;
                end else y <= y + 1'b1;
            end else x <= x + 1'b1;
            expected_active <= active;
            expected_frame <= frames;
            expected_indexed <= format == 0;
            expected_index <= f_byte(1 + int'(y) * int'(pitch) + int'(x));
            expected_rgb <= {f_byte(3 + int'(y) * int'(pitch) + int'(x) * 3),
                             f_byte(2 + int'(y) * int'(pitch) + int'(x) * 3),
                             f_byte(1 + int'(y) * int'(pitch) + int'(x) * 3)};
        end
    end

    always @(negedge pixel_clk) begin
        if (rst_n && expected_frame >= 1 && expected_active && !stall) begin
            if (!pixel_valid || indexed != expected_indexed)
                $fatal(1, "FAIL scanout pixel validity");
            if (expected_indexed ? index !== expected_index : rgb !== expected_rgb)
                $fatal(1, "FAIL scanout data index=%h rgb=%h expected=%h/%h", index, rgb, expected_index, expected_rgb);
            checked++;
        end
    end

    initial begin
        mem_clk = 0;
        pixel_clk = 0;
        rst_n = 0;
        enable = 1;
        stall = 0;
        format = 3;
        pitch = 23;
        checked = 0;
        repeat (5) @(negedge pixel_clk);
        rst_n = 1;
        wait (frames == 3);
        format = 0;
        pitch = 9;
        rst_n = 0;
        repeat (5) @(negedge pixel_clk);
        rst_n = 1;
        wait (frames == 3);
        if (checked < 100)
            $fatal(1, "FAIL insufficient scanout coverage %0d", checked);
        @(negedge pixel_clk);
        rst_n = 0;
        stall = 1;
        repeat (5) @(negedge pixel_clk);
        rst_n = 1;
        wait (underflow);
        $display("PASS vga_scanout_tb");
        $finish;
    end
    initial begin
        repeat (10000) @(posedge pixel_clk);
        $fatal(1, "FAIL scanout timeout");
    end
endmodule
