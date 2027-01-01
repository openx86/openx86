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
//  File       : vga_timing.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VESA raster timing for three display resolutions.
// ----------------------------------------------------------------------------
//  Description:
//  Generates pixel coordinates, blanking and sync signals in the pixel clock
//  domain. Mode changes are applied at frame boundaries. The mode input must
//  be synchronized and held stable by the caller.
// ============================================================================

module vga_timing (
    input  logic [1: 0]  i_mode, // Mode
    input  logic        i_pixel_enable, // Enables pixel
    output logic [10: 0] o_x, // X
    output logic [9: 0]  o_y, // Y
    output logic        o_active, // Active
    output logic        o_hblank, // Hblank
    output logic        o_vretrace, // Vretrace
    output logic        o_hsync, // Horizontal sync
    output logic        o_vsync, // Vertical sync
    output logic        o_frame_start, // Frame start
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);
    logic [1: 0] mode;
    logic [10: 0] x, h_visible, h_start, h_end, h_total;
    logic [9: 0] y, v_visible, v_start, v_end, v_total;
    logic h_pulse, v_pulse;

    always_comb begin
        h_visible = 11'd640;
        h_start = 11'd656;
        h_end = 11'd752;
        h_total = 11'd800;
        v_visible = 10'd480;
        v_start = 10'd490;
        v_end = 10'd492;
        v_total = 10'd525;
        unique case (mode)
            2'd1: begin
                h_visible = 11'd800;
                h_start = 11'd840;
                h_end = 11'd968;
                h_total = 11'd1056;
                v_visible = 10'd600;
                v_start = 10'd601;
                v_end = 10'd605;
                v_total = 10'd628;
            end
            2'd2: begin
                h_visible = 11'd1024;
                h_start = 11'd1048;
                h_end = 11'd1184;
                h_total = 11'd1344;
                v_visible = 10'd768;
                v_start = 10'd771;
                v_end = 10'd777;
                v_total = 10'd806;
            end
            default: begin end
        endcase
    end

    assign o_x = x;
    assign o_y = y;
    assign o_active = x < h_visible && y < v_visible;
    assign o_hblank = x >= h_visible;
    assign h_pulse = x >= h_start && x < h_end;
    assign v_pulse = y >= v_start && y < v_end;
    assign o_vretrace = v_pulse;
    assign o_hsync = mode == 2'd1 ? h_pulse : !h_pulse;
    assign o_vsync = mode == 2'd1 ? v_pulse : !v_pulse;
    assign o_frame_start = x == 0 && y == 0 && i_pixel_enable;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x <= 11'd0;
            y <= 10'd0;
            mode <= 2'd0;
        end else if (i_pixel_enable) begin
            if (x == h_total - 11'd1) begin
                x <= 11'd0;
                if (y == v_total - 10'd1) begin
                    y <= 10'd0;
                    mode <= i_mode == 2'd3 ? 2'd0 : i_mode;
                end else
                    y <= y + 10'd1;
            end else
                x <= x + 11'd1;
        end
    end
endmodule
