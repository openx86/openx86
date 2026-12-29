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
//  File       : vga_port.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA timing generator producing horizontal/vertical sync, active video and
//  pixel coordinates from the character clock.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes vram_rd_data.
//
//  The output interface includes vram_rd_addr, vga_hsync, vga_vsync, vga_r,
//  vga_g, vga_b, h_count, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates h_count and v_count.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates vga_hsync and vga_vsync.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates vram_rd_addr.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates vga_r, vga_g and vga_b.
//
//  Continuous assignments include h_visible = (h_count < W_H_CNT'(H_VISIBLE));
//  v_visible = (v_count < W_V_CNT'(V_VISIBLE)); video_active = (rst_n) &&
//  h_visible && v_visible.
//
//  Clocked updates include v_count <= v_count + W_V_CNT'(1); h_count <=
//  h_count + W_H_CNT'(1); vram_rd_addr <= vram_rd_addr + 1'b1; vga_r <=
//  {vram_rd_data[ 7: 5], 1'b0}; vga_g <= {vram_rd_data[ 4: 2], 1'b0}; vga_b <=
//  {vram_rd_data[ 1: 0], vram_rd_data[ 1: 0]}.
// ============================================================================

module vga_port #(
    parameter int P_VRAM_ADDR_WIDTH = 19
) (
    // =========================
    // VRAM read interface
    // =========================
    output logic [P_VRAM_ADDR_WIDTH-1: 0] vram_rd_addr,
    input  logic [7: 0]                   vram_rd_data,

    // =========================
    // VGA physical signal outputs
    // =========================
    output logic                          vga_hsync,
    output logic                          vga_vsync,
    output logic [3: 0]                   vga_r,
    output logic [3: 0]                   vga_g,
    output logic [3: 0]                   vga_b,

    // =========================
    // timing outputs (for other modules)
    // =========================
    output logic [$clog2(800)-1: 0]       h_count,
    output logic [$clog2(525)-1: 0]       v_count,
    output logic                          video_active,

    // =========================
    // clock and reset
    // =========================
    input  logic                          rst_n,
    input  logic                          clk
);

    // ============================================================
    // constants and parameters (based on IBM VGA 640x480@60Hz standard timing)
    // ============================================================
    // 640x480 @ 60Hz, pixel clock 25.175MHz, typical timing parameters:
    // - horizontal: visible 640, front porch 16, sync 96, back porch 48 → total 800
    // - vertical: visible 480, front porch 10, sync 2, back porch 33 → total 525

    localparam int H_VISIBLE   = 640;
    localparam int H_FRONT_POR = 16;
    localparam int H_SYNC      = 96;
    localparam int H_BACK_POR  = 48;
    localparam int H_TOTAL     = H_VISIBLE + H_FRONT_POR + H_SYNC + H_BACK_POR; // 800

    localparam int V_VISIBLE   = 480;
    localparam int V_FRONT_POR = 10;
    localparam int V_SYNC      = 2;
    localparam int V_BACK_POR  = 33;
    localparam int V_TOTAL     = V_VISIBLE + V_FRONT_POR + V_SYNC + V_BACK_POR; // 525

    localparam int W_H_CNT     = $clog2(H_TOTAL);
    localparam int W_V_CNT     = $clog2(V_TOTAL);

    // ============================================================
    // VGA timing generator (640x480@60Hz)
    // ============================================================

    // ============================================================
    // row/column visible area flags (excluding blanking)
    // ============================================================
    logic h_visible;
    logic v_visible;

    assign h_visible = (h_count < W_H_CNT'(H_VISIBLE));
    assign v_visible = (v_count < W_V_CNT'(V_VISIBLE));

    // ============================================================
    // pixel/row/frame counter: 800x525 scan counter
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_scan_counter
        if (~rst_n) begin
            h_count <= '0;
            v_count <= '0;
        end else begin
            if (h_count == W_H_CNT'(H_TOTAL - 1)) begin
                h_count <= '0;
                if (v_count == W_V_CNT'(V_TOTAL - 1)) begin
                    v_count <= '0;
                end else begin
                    v_count <= v_count + W_V_CNT'(1);
                end
            end else begin
                h_count <= h_count + W_H_CNT'(1);
            end
        end
    end

    // ============================================================
    // visible area
    // ============================================================
    assign video_active = (rst_n) && h_visible && v_visible;

    // Generate active-low HSYNC/VSYNC pulse windows
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            vga_hsync <= 1'b1;
            vga_vsync <= 1'b1;
        end else begin
            // HSYNC: after the visible area, low during the sync interval of front porch + sync + back porch
            if (h_count >= W_H_CNT'(H_VISIBLE + H_FRONT_POR) &&
                h_count <  W_H_CNT'(H_VISIBLE + H_FRONT_POR + H_SYNC)) begin
                vga_hsync <= 1'b0;
            end else begin
                vga_hsync <= 1'b1;
            end

            // VSYNC: after the visible area, low during the sync interval of front porch + sync + back porch
            if (v_count >= W_V_CNT'(V_VISIBLE + V_FRONT_POR) &&
                v_count <  W_V_CNT'(V_VISIBLE + V_FRONT_POR + V_SYNC)) begin
                vga_vsync <= 1'b0;
            end else begin
                vga_vsync <= 1'b1;
            end
        end
    end

    // ------------------------------------------------------------------------
    // Frame-buffer read address generation (linear, pixel-by-pixel increment)
    // ------------------------------------------------------------------------

    // Increment vram_rd_addr linearly within the visible area; reset at frame start
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            vram_rd_addr <= '0;
        end else begin
            if (video_active) begin
                // Increment the address linearly across the entire visible area
                if (h_count == 0 && v_count == 0) begin
                    vram_rd_addr <= '0;
                end else begin
                    vram_rd_addr <= vram_rd_addr + 1'b1;
                end
            end else if (h_count == 0 && v_count == 0) begin
                // reset at the start of each frame
                vram_rd_addr <= '0;
            end
        end
    end

    // ------------------------------------------------------------------------
    // Simplified palette / pixel format
    // ------------------------------------------------------------------------
    // Assume each VRAM byte is an 8-bit direct color: RRRGGGBB
    //   - R: [ 7:  5]
    //   - G: [ 4:  2]
    //   - B: [ 1: 0]
    // expanded to 4-bit VGA R/G/B outputs.

    // Expand RRRGGGBB to 4:4:4 RGB; output black during blanking
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end else begin
            if (video_active) begin
                vga_r <= {vram_rd_data[ 7:  5], 1'b0};
                vga_g <= {vram_rd_data[ 4:  2], 1'b0};
                vga_b <= {vram_rd_data[ 1: 0], vram_rd_data[ 1: 0]};
            end else begin
                vga_r <= 4'h0;
                vga_g <= 4'h0;
                vga_b <= 4'h0;
            end
        end
    end

endmodule
