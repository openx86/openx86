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
//  File       : pci_vga_display.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI VGA and VBE display pipeline.
// ----------------------------------------------------------------------------
//  Description:
//  Connects the PCI VGA register interface to framebuffer scanout and a
//  shared VRAM arbiter. Pixel timing and palette reads use the pixel clock.
//  The memory port addresses VRAM relative to its reserved backing store.
//  Packed VBE modes are rendered here. Legacy text and planar scanout require
//  a separate renderer.
// ============================================================================

module pci_vga_display #(
    parameter int P_VRAM_BYTES = 4 * 1024 * 1024, // Video memory bytes
    parameter bit P_DIVIDE_640_PIXEL = 1'b0 // Divide 640 pixel
) (
    input  logic          i_cfg_select, // Configuration select
    input  logic          i_cfg_write, // Configuration write
    input  logic [5: 0]   i_cfg_reg, // Configuration register
    input  logic [3: 0]   i_cfg_be, // Configuration byte enable
    input  logic [31: 0]  i_cfg_wdata, // Configuration write data
    output logic [31: 0]  o_cfg_rdata, // Configuration read data
    input  logic          i_io_valid, // Indicates a valid I/O transfer
    input  logic          i_io_write, // I/O write
    input  logic [15: 0]  i_io_addr, // I/O address
    input  logic [1: 0]   i_io_be, // I/O byte enable
    input  logic [15: 0]  i_io_wdata, // I/O write data
    output logic          o_io_ready, // Indicates readiness for I/O
    output logic [15: 0]  o_io_rdata, // I/O read data
    output logic          o_legacy_write, // Legacy write
    output logic [15: 0]  o_legacy_addr, // Legacy address
    output logic [7: 0]   o_legacy_wdata, // Legacy write data
    input  logic          i_mem_valid, // Indicates a valid memory transfer
    input  logic          i_mem_write, // Memory write
    input  logic [31: 0]  i_mem_addr, // Memory address
    input  logic [7: 0]   i_mem_wdata, // Memory write data
    output logic          o_mem_ready, // Indicates readiness for memory
    output logic [7: 0]   o_mem_rdata, // Memory read data
    output logic          o_vram_valid, // Indicates a valid video memory transfer
    output logic          o_vram_write, // Video memory write
    output logic [31: 0]  o_vram_addr, // Video memory address
    output logic [31: 0]  o_vram_wdata, // Video memory write data
    output logic [3: 0]   o_vram_be, // Video memory byte enable
    input  logic          i_vram_ready, // Indicates readiness for video memory
    input  logic [31: 0]  i_vram_rdata, // Video memory read data
    output logic [23: 0]  o_rgb, // RGB
    output logic          o_hsync, // Horizontal sync
    output logic          o_vsync, // Vertical sync
    output logic          o_underflow, // Underflow
    output logic          o_vbe_enabled, // Vbe enabled
    output logic [31: 0]  o_lfb_base, // Lfb base
    output logic [31: 0]  o_rom_base, // ROM base
    output logic          o_rom_enable, // Enables ROM
    output logic [15: 0]  o_bank, // Bank
    output logic [2: 0]   o_command, // Command
    input  logic          i_mem_clk, // Memory clock
    input  logic          i_mem_rst_n, // Memory reset (active-low)
    input  logic          i_pixel_clk, // Pixel clock
    input  logic          i_pixel_rst_n // Pixel reset (active-low)
);
    logic cpu_vvalid, cpu_vwrite, cpu_vready, scan_valid, scan_ready;
    logic [31: 0] cpu_vaddr, cpu_vdata, cpu_vrdata, scan_addr, scan_data;
    logic [3: 0] cpu_vbe;
    logic [1: 0] master_ready;
    logic [63: 0] master_rdata;
    logic vbe_enabled;
    logic [15: 0] xres, yres, bpp, x_offset, y_offset;
    logic [17: 0] pitch;
    logic [2: 0] format;
    logic [2: 0] bytes_per_pixel;
    wire logic [31: 0] base = 32'(y_offset) * 32'(pitch) + 32'(x_offset) * 32'(bytes_per_pixel);
    logic [10: 0] x;
    logic [9: 0] y;
    logic active, hblank, vretrace, hsync, vsync;
    logic [1: 0] mode;
    (* async_reg = "true" *) logic [1: 0] mode_sync1, mode_sync2;
    (* async_reg = "true" *) logic hblank_sync1, hblank_sync2, vretrace_sync1, vretrace_sync2;
    logic [7: 0] palette_index;
    logic [17: 0] palette_rgb;
    logic [23: 0] scan_rgb, direct_q;
    logic indexed, pixel_valid, indexed_q, pixel_valid_q;
    logic hsync_q, vsync_q;
    logic pixel_phase, pixel_enable;
    assign pixel_enable = !P_DIVIDE_640_PIXEL || mode_sync2 != 2'd0 || pixel_phase;

    always_comb begin
        format = 3'd0;
        bytes_per_pixel = 3'd1;
        unique case (bpp)
            16'd15: begin format = 3'd1; bytes_per_pixel = 3'd2; end
            16'd16: begin format = 3'd2; bytes_per_pixel = 3'd2; end
            16'd24: begin format = 3'd3; bytes_per_pixel = 3'd3; end
            16'd32: begin format = 3'd4; bytes_per_pixel = 3'd4; end
            default: begin end
        endcase
        mode = xres == 16'd1024 ? 2'd2 : xres == 16'd800 ? 2'd1 : 2'd0;
    end

    assign o_vbe_enabled = vbe_enabled;
    assign cpu_vrdata = master_rdata[31: 0];
    assign scan_data = master_rdata[63: 32];
    assign cpu_vready = master_ready[0];
    assign scan_ready = master_ready[1];

    pci_vga #(.P_VRAM_BYTES (P_VRAM_BYTES)) u_vga (
        .i_cfg_select     (i_cfg_select),
        .i_cfg_write      (i_cfg_write),
        .i_cfg_reg        (i_cfg_reg),
        .i_cfg_be         (i_cfg_be),
        .i_cfg_wdata      (i_cfg_wdata),
        .o_cfg_rdata      (o_cfg_rdata),
        .i_io_valid       (i_io_valid),
        .i_io_write       (i_io_write),
        .i_io_addr        (i_io_addr),
        .i_io_be          (i_io_be),
        .i_io_wdata       (i_io_wdata),
        .o_io_ready       (o_io_ready),
        .o_io_rdata       (o_io_rdata),
        .o_legacy_write   (o_legacy_write),
        .o_legacy_addr    (o_legacy_addr),
        .o_legacy_wdata   (o_legacy_wdata),
        .i_mem_valid      (i_mem_valid),
        .i_mem_write      (i_mem_write),
        .i_mem_addr       (i_mem_addr),
        .i_mem_wdata      (i_mem_wdata),
        .o_mem_ready      (o_mem_ready),
        .o_mem_rdata      (o_mem_rdata),
        .o_vram_valid     (cpu_vvalid),
        .o_vram_write     (cpu_vwrite),
        .o_vram_addr      (cpu_vaddr),
        .o_vram_wdata     (cpu_vdata),
        .o_vram_be        (cpu_vbe),
        .i_vram_ready     (cpu_vready),
        .i_vram_rdata     (cpu_vrdata),
        .i_hblank         (hblank_sync2),
        .i_vretrace       (vretrace_sync2),
        .i_palette_index  (palette_index),
        .o_palette_rgb    (palette_rgb),
        .o_vbe_enabled    (vbe_enabled),
        .o_lfb_base       (o_lfb_base),
        .o_rom_base       (o_rom_base),
        .o_rom_enable     (o_rom_enable),
        .o_bank           (o_bank),
        .o_command        (o_command),
        .o_xres           (xres),
        .o_yres           (yres),
        .o_bpp            (bpp),
        .o_x_offset       (x_offset),
        .o_y_offset       (y_offset),
        .o_pitch          (pitch),
        .i_palette_clk    (i_pixel_clk),
        .clk              (i_mem_clk),
        .rst_n            (i_mem_rst_n)
    );

    pci_bus_arbiter #(.P_MASTER_COUNT (2)) u_arbiter (
        .i_master_valid  ({scan_valid, cpu_vvalid}),
        .i_master_write  ({1'b0, cpu_vwrite}),
        .i_master_addr   ({scan_addr, cpu_vaddr}),
        .i_master_wdata  ({32'h0000_0000, cpu_vdata}),
        .i_master_be     ({4'hF, cpu_vbe}),
        .o_master_ready  (master_ready),
        .o_master_error  (),
        .o_master_rdata  (master_rdata),
        .o_target_valid  (o_vram_valid),
        .o_target_write  (o_vram_write),
        .o_target_addr   (o_vram_addr),
        .o_target_wdata  (o_vram_wdata),
        .o_target_be     (o_vram_be),
        .i_target_ready  (i_vram_ready),
        .i_target_error  (1'b0),
        .i_target_rdata  (i_vram_rdata),
        .clk             (i_mem_clk),
        .rst_n           (i_mem_rst_n)
    );

    vga_timing u_timing (
        .i_mode         (mode_sync2),
        .i_pixel_enable (pixel_enable),
        .o_x            (x),
        .o_y            (y),
        .o_active       (active),
        .o_hblank       (hblank),
        .o_vretrace     (vretrace),
        .o_hsync        (hsync),
        .o_vsync        (vsync),
        .o_frame_start  (),
        .clk            (i_pixel_clk),
        .rst_n          (i_pixel_rst_n)
    );

    vga_scanout u_scanout (
        .i_base         (base),
        .i_pitch        (pitch),
        .i_width        (xres),
        .i_height       (yres),
        .i_format       (format),
        .i_enable       (vbe_enabled),
        .o_mem_valid    (scan_valid),
        .o_mem_addr     (scan_addr),
        .i_mem_ready    (scan_ready),
        .i_mem_rdata    (scan_data),
        .i_x            (x),
        .i_y            (y),
        .i_line_start   (x == 0 && pixel_enable),
        .i_active       (active && {5'd0, x} < xres && {6'd0, y} < yres),
        .o_rgb          (scan_rgb),
        .o_index        (palette_index),
        .o_indexed      (indexed),
        .o_pixel_valid  (pixel_valid),
        .o_underflow    (o_underflow),
        .i_mem_clk      (i_mem_clk),
        .i_mem_rst_n    (i_mem_rst_n),
        .i_pixel_clk    (i_pixel_clk),
        .i_pixel_rst_n  (i_pixel_rst_n)
    );

    always_ff @(posedge i_mem_clk or negedge i_mem_rst_n) begin
        if (!i_mem_rst_n) begin
            hblank_sync1 <= 1'b0;
            hblank_sync2 <= 1'b0;
            vretrace_sync1 <= 1'b0;
            vretrace_sync2 <= 1'b0;
        end else begin
            hblank_sync1 <= hblank;
            hblank_sync2 <= hblank_sync1;
            vretrace_sync1 <= vretrace;
            vretrace_sync2 <= vretrace_sync1;
        end
    end

    always_ff @(posedge i_pixel_clk or negedge i_pixel_rst_n) begin
        if (!i_pixel_rst_n) begin
            pixel_phase <= 1'b0;
            mode_sync1 <= '0;
            mode_sync2 <= '0;
            hsync_q <= 1'b1;
            vsync_q <= 1'b1;
            o_hsync <= 1'b1;
            o_vsync <= 1'b1;
            direct_q <= '0;
            indexed_q <= 1'b0;
            pixel_valid_q <= 1'b0;
        end else begin
            pixel_phase <= !pixel_phase;
            mode_sync1 <= mode;
            mode_sync2 <= mode_sync1;
            hsync_q <= hsync;
            vsync_q <= vsync;
            o_hsync <= hsync_q;
            o_vsync <= vsync_q;
            direct_q <= scan_rgb;
            indexed_q <= indexed;
            pixel_valid_q <= pixel_valid;
        end
    end

    assign o_rgb = !pixel_valid_q ? 24'h000000 : indexed_q ?
                   {palette_rgb[17:12], palette_rgb[17:16],
                    palette_rgb[11:6], palette_rgb[11:10],
                    palette_rgb[5:0], palette_rgb[5:4]} : direct_q;
endmodule
