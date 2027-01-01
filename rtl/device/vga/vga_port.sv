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
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA timing generator producing horizontal/vertical sync, active video and
//  pixel coordinates from the character clock.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_vram_rd_data.
//
//  The output interface includes o_vram_rd_addr, o_vga_hsync, o_vga_vsync, o_vga_r,
//  o_vga_g, o_vga_b, o_h_count, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_h_count and o_v_count.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_vga_hsync and o_vga_vsync.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_vram_rd_addr.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_vga_r, o_vga_g and o_vga_b.
//
//  Continuous assignments include h_visible = (o_h_count < LP_W_H_CNT'(LP_H_VISIBLE));
//  v_visible = (o_v_count < LP_W_V_CNT'(LP_V_VISIBLE)); o_video_active = (rst_n) &&
//  h_visible && v_visible.
//
//  Clocked updates include o_v_count <= o_v_count + LP_W_V_CNT'(1); o_h_count <=
//  o_h_count + LP_W_H_CNT'(1); o_vram_rd_addr <= o_vram_rd_addr + 1'b1; o_vga_r <=
//  {i_vram_rd_data[ 7: 5], 1'b0}; o_vga_g <= {i_vram_rd_data[ 4: 2], 1'b0}; o_vga_b <=
//  {i_vram_rd_data[ 1: 0], i_vram_rd_data[ 1: 0]}.
// ============================================================================

module vga_port #(
    parameter int P_VRAM_ADDR_WIDTH = 19 // Width of video memory address in bits
) (
    // =========================
    // VRAM read interface
    // =========================
    output logic [P_VRAM_ADDR_WIDTH-1: 0] o_vram_rd_addr, // Video memory read address
    input  logic [7: 0]                   i_vram_rd_data, // Video memory read data
    // =========================
    // VGA physical signal outputs
    // =========================
    output logic                          o_vga_hsync, // VGA horizontal sync
    output logic                          o_vga_vsync, // VGA vertical sync
    output logic [3: 0]                   o_vga_r, // VGA red channel
    output logic [3: 0]                   o_vga_g, // VGA green channel
    output logic [3: 0]                   o_vga_b, // VGA blue channel
    // =========================
    // timing outputs (for other modules)
    // =========================
    output logic [$clog2(800)-1: 0]       o_h_count, // H count
    output logic [$clog2(525)-1: 0]       o_v_count, // V count
    output logic                          o_video_active, // Video active
    // =========================
    // clock and reset
    // =========================
    input  logic                          clk, // Module clock
    input  logic                          rst_n // Active-low reset
);

    // ============================================================
    // constants and parameters (based on IBM VGA 640x480@60Hz standard timing)
    // ============================================================
    // 640x480 @ 60Hz, pixel clock 25.175MHz, typical timing parameters:
    // - horizontal: visible 640, front porch 16, sync 96, back porch 48 → total 800
    // - vertical: visible 480, front porch 10, sync 2, back porch 33 → total 525

    localparam int LP_H_VISIBLE   = 640; // H visible constant
    localparam int LP_H_FRONT_POR = 16; // H front por constant
    localparam int LP_H_SYNC      = 96; // H sync constant
    localparam int LP_H_BACK_POR  = 48; // H back por constant
    localparam int LP_H_TOTAL     = LP_H_VISIBLE + LP_H_FRONT_POR + LP_H_SYNC + LP_H_BACK_POR; // 800

    localparam int LP_V_VISIBLE   = 480; // V visible constant
    localparam int LP_V_FRONT_POR = 10; // V front por constant
    localparam int LP_V_SYNC      = 2; // V sync constant
    localparam int LP_V_BACK_POR  = 33; // V back por constant
    localparam int LP_V_TOTAL     = LP_V_VISIBLE + LP_V_FRONT_POR + LP_V_SYNC + LP_V_BACK_POR; // 525

    localparam int LP_W_H_CNT     = $clog2(LP_H_TOTAL); // Write h count constant
    localparam int LP_W_V_CNT     = $clog2(LP_V_TOTAL); // Write v count constant

    // ============================================================
    // VGA timing generator (640x480@60Hz)
    // ============================================================

    // ============================================================
    // row/column visible area flags (excluding blanking)
    // ============================================================
    wire logic h_visible = (o_h_count < LP_W_H_CNT'(LP_H_VISIBLE));
    wire logic v_visible = (o_v_count < LP_W_V_CNT'(LP_V_VISIBLE));


    // ============================================================
    // pixel/row/frame counter: 800x525 scan counter
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_scan_counter
        if (~rst_n) begin
            o_h_count <= '0;
            o_v_count <= '0;
        end else begin
            if (o_h_count == LP_W_H_CNT'(LP_H_TOTAL - 1)) begin
                o_h_count <= '0;
                if (o_v_count == LP_W_V_CNT'(LP_V_TOTAL - 1)) begin
                    o_v_count <= '0;
                end else begin
                    o_v_count <= o_v_count + LP_W_V_CNT'(1);
                end
            end else begin
                o_h_count <= o_h_count + LP_W_H_CNT'(1);
            end
        end
    end

    // ============================================================
    // visible area
    // ============================================================
    assign o_video_active = (rst_n) && h_visible && v_visible;

    // Generate active-low HSYNC/VSYNC pulse windows
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            o_vga_hsync <= 1'b1;
            o_vga_vsync <= 1'b1;
        end else begin
            // HSYNC: after the visible area, low during the sync interval of front porch + sync + back porch
            if (o_h_count >= LP_W_H_CNT'(LP_H_VISIBLE + LP_H_FRONT_POR) &&
                o_h_count <  LP_W_H_CNT'(LP_H_VISIBLE + LP_H_FRONT_POR + LP_H_SYNC)) begin
                o_vga_hsync <= 1'b0;
            end else begin
                o_vga_hsync <= 1'b1;
            end

            // VSYNC: after the visible area, low during the sync interval of front porch + sync + back porch
            if (o_v_count >= LP_W_V_CNT'(LP_V_VISIBLE + LP_V_FRONT_POR) &&
                o_v_count <  LP_W_V_CNT'(LP_V_VISIBLE + LP_V_FRONT_POR + LP_V_SYNC)) begin
                o_vga_vsync <= 1'b0;
            end else begin
                o_vga_vsync <= 1'b1;
            end
        end
    end

    // ------------------------------------------------------------------------
    // Frame-buffer read address generation (linear, pixel-by-pixel increment)
    // ------------------------------------------------------------------------

    // Increment o_vram_rd_addr linearly within the visible area; reset at frame start
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            o_vram_rd_addr <= '0;
        end else begin
            if (o_video_active) begin
                // Increment the address linearly across the entire visible area
                if (o_h_count == 0 && o_v_count == 0) begin
                    o_vram_rd_addr <= '0;
                end else begin
                    o_vram_rd_addr <= o_vram_rd_addr + 1'b1;
                end
            end else if (o_h_count == 0 && o_v_count == 0) begin
                // reset at the start of each frame
                o_vram_rd_addr <= '0;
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
            o_vga_r <= 4'h0;
            o_vga_g <= 4'h0;
            o_vga_b <= 4'h0;
        end else begin
            if (o_video_active) begin
                o_vga_r <= {i_vram_rd_data[ 7:  5], 1'b0};
                o_vga_g <= {i_vram_rd_data[ 4:  2], 1'b0};
                o_vga_b <= {i_vram_rd_data[ 1: 0], i_vram_rd_data[ 1: 0]};
            end else begin
                o_vga_r <= 4'h0;
                o_vga_g <= 4'h0;
                o_vga_b <= 4'h0;
            end
        end
    end

endmodule
