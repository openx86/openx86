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
//  File        : vga_graphics_adapter.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : vga_graphics_adapter module
// ----------------------------------------------------------------------------
//  Module Overview:
//  VGA graphics adapter exposing the A0000-BFFFF VRAM window and 0x3C0-0x3DF
//  I/O registers with raster timing.
// ============================================================================

// VGA Graphics Adapter — VRAM window 0xA0000–0xBFFFF + VGA I/O 0x03C0–0x03DF
module vga_graphics_adapter (
    // =========================
    // CPU I/O port access
    // =========================
    input  logic         io_en_w,
    input  logic         io_en_r,
    input  logic [15: 0] io_addr,
    input  logic [ 7: 0] io_data_w,
    output logic [ 7: 0] io_data_r,

    // =========================
    // CPU memory access (VRAM window)
    // =========================
    input  logic         mem_en_w,
    input  logic         mem_en_r,
    input  logic [19: 0] mem_addr,
    input  logic [ 7: 0] mem_data_w,
    output logic [ 7: 0] mem_data_r,

    // =========================
    // VGA physical signals
    // =========================
    output logic         vga_hsync,
    output logic         vga_vsync,
    output logic [ 3: 0] vga_r,
    output logic [ 3: 0] vga_g,
    output logic [ 3: 0] vga_b,

    // =========================
    // clock and reset
    // =========================
    input  logic rst_n,
    input  logic clk
);

    // ============================================================
    // VGA VRAM: one frame 640×480 byte linear buffer
    // ============================================================
    localparam int VRAM_SIZE_BYTES = 640 * 480;
    localparam int VRAM_ADDR_WIDTH = $clog2(VRAM_SIZE_BYTES);
    localparam int VRAM_DEPTH      = VRAM_SIZE_BYTES;

    // ============================================================
    // simplified I/O port definitions (referencing IBM VGA ports, subset implementation)
    // Implemented registers:
    //   - 0x03C2: MISC output register (lower 3 bits for display enable/disable)
    //   - 0x03DA: input status register 1 (VSYNC/HSYNC status bits)
    // Other ports reserved for future expansion.

    localparam logic [15: 0] PORT_MISC_OUT  = 16'h03C2;
    localparam logic [15: 0] PORT_STATUS1   = 16'h03DA;
    localparam logic [15: 0] PORT_MODE_REG  = 16'h03C0;  // mode select register (simplified)

    // Mode definitions
    localparam logic [ 1: 0] MODE_GRAPHICS     = 2'b00;
    localparam logic [ 1: 0] MODE_TEXT_COLOR   = 2'b01;
    localparam logic [ 1: 0] MODE_TEXT_INTENSE = 2'b10;
    localparam logic [ 1: 0] MODE_13H          = 2'b11;

    // ============================================================
    // MISC output register (lower bits control display-related switches)
    // ============================================================
    logic [ 7: 0] misc_out_reg;

    // ============================================================
    // current display mode: graphics / color text / intense text
    // ============================================================
    logic [ 1: 0] vga_mode;

    // ============================================================
    // VRAM: true dual-port — port A CPU R/W, port B VGA scan
    // ============================================================
    logic [VRAM_ADDR_WIDTH-1: 0] vram_rd_addr;
    logic [ 7: 0]                 vram_rd_data;
    logic [VRAM_ADDR_WIDTH-1: 0] vram_cpu_addr;
    logic [ 7: 0]                 vram_cpu_rdata;

    assign vram_cpu_addr = mem_addr[VRAM_ADDR_WIDTH-1:0];
    assign mem_data_r    = vram_cpu_rdata;

    true_dual_port_ram #(
        .P_DATA_WIDTH (8),
        .P_ADDR_WIDTH (VRAM_ADDR_WIDTH),
        .P_DEPTH      (VRAM_DEPTH)
    ) vram_inst (
        .i_wea    (mem_en_w),
        .i_addra  (vram_cpu_addr),
        .i_wdataa (mem_data_w),
        .o_rdataa (vram_cpu_rdata),
        .i_web    (1'b0),
        .i_addrb  (vram_scan_addr),
        .i_wdatab (8'h0),
        .o_rdatab (vram_rd_data),
        .clk      (clk),
        .rst_n    (rst_n)
    );

    // ------------------------------------------------------------------------
    // VGA timing generation (shared)
    // ------------------------------------------------------------------------

    // Timing counters and visible-window flags (driven by vga_port)
    logic [$clog2(800)-1: 0] h_count;
    logic [$clog2(525)-1: 0] v_count;
    logic video_active;

    logic [VRAM_ADDR_WIDTH-1: 0] vram_scan_addr;
    logic [ 3: 0] vga_r_mode13;
    logic [ 3: 0] vga_g_mode13;
    logic [ 3: 0] vga_b_mode13;
    logic [15: 0] mode13_vram_addr;
    logic         mode13_active;
    logic         mode13_read_active;

    assign mode13_active    = (vga_mode == MODE_13H) && video_active &&
                              (h_count < 10'd320) && (v_count < 10'd200);
    assign mode13_vram_addr = 16'(v_count) * 16'd320 + 16'(h_count);
    assign vram_scan_addr   = (vga_mode == MODE_13H) ?
                              VRAM_ADDR_WIDTH'(mode13_vram_addr) : vram_rd_addr;

    // Functional block: Expand the 8-bit mode-13 palette index into 4-4-4 RGB outputs on the readback path.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            mode13_read_active <= 1'b0;
            vga_r_mode13       <= 4'h0;
            vga_g_mode13       <= 4'h0;
            vga_b_mode13       <= 4'h0;
        end else begin
            // Port B of VRAM registers the addressed pixel before RGB encoding.
            mode13_read_active <= mode13_active;
            vga_r_mode13       <= mode13_read_active ? {vram_rd_data[ 7: 5], 1'b0} : 4'h0;
            vga_g_mode13       <= mode13_read_active ? {vram_rd_data[ 4: 2], 1'b0} : 4'h0;
            vga_b_mode13       <= mode13_read_active ? {vram_rd_data[ 1: 0], vram_rd_data[ 1: 0]} : 4'h0;
        end
    end

    // Graphics-mode RGB (RRRGGGBB expansion)
    logic [ 3: 0] vga_r_graphics;
    logic [ 3: 0] vga_g_graphics;
    logic [ 3: 0] vga_b_graphics;

    // Intermediate text RGB declarations (currently unused in the final mux; retained to avoid a wide change)

    // VRAM word addresses and readback data from text submodules (color and intense paths computed separately, then muxed by mode to avoid multiple drivers)
    logic [12: 0] text_vram_addr_color;
    logic [12: 0] text_vram_addr_intense;
    logic [12: 0] text_vram_addr;
    logic [ 7: 0] text_vram_char_data;
    logic [ 7: 0] text_vram_attr_data;
    logic [ 7: 0] text_vram_char_data_reg;
    logic [ 7: 0] text_vram_attr_data_reg;

    assign text_vram_char_data = text_vram_char_data_reg;
    assign text_vram_attr_data = text_vram_attr_data_reg;

    // Combinational logic block
    always_comb begin
        unique case (vga_mode)
            MODE_TEXT_COLOR:   text_vram_addr = text_vram_addr_color;
            MODE_TEXT_INTENSE: text_vram_addr = text_vram_addr_intense;
            default:            text_vram_addr = '0;
        endcase
    end

    // Text-mode VRAM address mapping (text mode uses the first 4000 bytes of VRAM)
    logic [VRAM_ADDR_WIDTH-1: 0] text_vram_rd_addr_char;  // index of the character-code byte in VRAM
    logic [VRAM_ADDR_WIDTH-1: 0] text_vram_rd_addr_attr;  // index of the attribute byte (+1 relative to the character)

    assign text_vram_rd_addr_char = VRAM_ADDR_WIDTH'(text_vram_addr[12: 1]);
    assign text_vram_rd_addr_attr = VRAM_ADDR_WIDTH'(text_vram_addr[12: 1]) + VRAM_ADDR_WIDTH'(1'b1);

    // Text-mode VRAM read address selection

    // Text mode: pipeline two VRAM reads to align character/attribute with vram_rd_data
    always_ff @(posedge clk) begin
        if (vga_mode != MODE_GRAPHICS) begin
            // Stage 1: read character code
            if (text_vram_rd_addr_char < 4000) begin
                text_vram_char_data_reg <= vram_rd_data;
            end
            // Stage 2: read attribute (one clock cycle later)
            if (text_vram_rd_addr_attr < 4000) begin
                text_vram_attr_data_reg <= vram_rd_data;
            end
        end
    end

    // Character generator interface (driven separately by text submodules, then muxed by mode)
    logic [ 7: 0] font_char_code_color;
    logic [ 7: 0] font_char_code_intense;
    logic [ 7: 0] font_char_code;
    logic [ 3: 0] font_row_index_color;
    logic [ 3: 0] font_row_index_intense;
    logic [ 3: 0] font_row_index;
    logic [ 7: 0] font_data;

    // Combinational logic block
    always_comb begin
        unique case (vga_mode)
            MODE_TEXT_COLOR: begin
                font_char_code = font_char_code_color;
                font_row_index = font_row_index_color;
            end
            MODE_TEXT_INTENSE: begin
                font_char_code = font_char_code_intense;
                font_row_index = font_row_index_intense;
            end
            default: begin
                font_char_code = '0;
                font_row_index = '0;
            end
        endcase
    end

    // VGA port (graphics mode)
    vga_port #(
        .P_VRAM_ADDR_WIDTH ( VRAM_ADDR_WIDTH )
    ) vga_port_inst (
        .vram_rd_addr (vram_rd_addr),
        .vram_rd_data (vram_rd_data),
        .vga_hsync    (vga_hsync),
        .vga_vsync    (vga_vsync),
        .vga_r        (vga_r_graphics),
        .vga_g        (vga_g_graphics),
        .vga_b        (vga_b_graphics),
        .h_count      (h_count),
        .v_count      (v_count),
        .video_active (video_active),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    // Character generator
    vga_font_rom font_rom_inst (
        .char_code (font_char_code),
        .row_index (font_row_index),
        .font_data (font_data),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    // Text-mode modules (selected by mode)
    logic [ 3: 0] vga_r_text_color;
    logic [ 3: 0] vga_g_text_color;
    logic [ 3: 0] vga_b_text_color;
    logic [ 3: 0] vga_r_text_intense; // intense text-mode RGB
    logic [ 3: 0] vga_g_text_intense;
    logic [ 3: 0] vga_b_text_intense;

    // Color text mode
    vga_text_color text_color_inst (
        .vram_rd_addr   (text_vram_addr_color),
        .vram_char_data (text_vram_char_data),
        .vram_attr_data (text_vram_attr_data),
        .font_char_code (font_char_code_color),
        .font_row_index (font_row_index_color),
        .font_data      (font_data),
        .vga_r          (vga_r_text_color),
        .vga_g          (vga_g_text_color),
        .vga_b          (vga_b_text_color),
        .h_count        (h_count),
        .v_count        (v_count),
        .video_active   (video_active),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Dim/intense text mode
    vga_text_intense text_intense_inst (
        .vram_rd_addr   (text_vram_addr_intense),
        .vram_char_data (text_vram_char_data),
        .vram_attr_data (text_vram_attr_data),
        .font_char_code (font_char_code_intense),
        .font_row_index (font_row_index_intense),
        .font_data      (font_data),
        .vga_r          (vga_r_text_intense),
        .vga_g          (vga_g_text_intense),
        .vga_b          (vga_b_text_intense),
        .h_count        (h_count),
        .v_count        (v_count),
        .video_active   (video_active),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Select between graphics and the two text pipelines according to vga_mode
    always_comb begin
        unique case (vga_mode)
            MODE_GRAPHICS: begin
                vga_r = vga_r_graphics;
                vga_g = vga_g_graphics;
                vga_b = vga_b_graphics;
            end
            MODE_13H: begin
                vga_r = vga_r_mode13;
                vga_g = vga_g_mode13;
                vga_b = vga_b_mode13;
            end
            MODE_TEXT_COLOR: begin // 80x25 color text
                vga_r = vga_r_text_color;
                vga_g = vga_g_text_color;
                vga_b = vga_b_text_color;
            end
            MODE_TEXT_INTENSE: begin // 80x25 intense/dim text palette
                vga_r = vga_r_text_intense;
                vga_g = vga_g_text_intense;
                vga_b = vga_b_text_intense;
            end
            default: begin // undefined mode falls back to graphics
                vga_r = vga_r_graphics;
                vga_g = vga_g_graphics;
                vga_b = vga_b_graphics;
            end
        endcase
    end

    // ------------------------------------------------------------------------
    // CPU I/O port access (simplified VGA registers)
    // ------------------------------------------------------------------------

    // Latch writable registers such as MISC/mode
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            misc_out_reg <= 8'h01; // display enabled by default with standard polarity selection (see the VGA specification)
            vga_mode     <= MODE_GRAPHICS; // graphics mode by default
        end else begin
            if (io_en_w) begin
                unique case (io_addr)
                    PORT_MISC_OUT: begin // miscellaneous output
                        misc_out_reg <= io_data_w;
                    end
                    PORT_MODE_REG: begin
                        vga_mode <= io_data_w[ 1: 0];
                    end
                    16'h03D4: begin
                        if (io_data_w == 8'h13)
                            vga_mode <= MODE_13H;
                    end
                    default: begin
                        // other ports not yet implemented
                    end
                endcase
            end
        end
    end

    // I/O read: combinational decode of status/MISC
    always_comb begin
        io_data_r = 8'hFF;

        if (io_en_r) begin
            unique case (io_addr)
                PORT_MISC_OUT: begin // MISC readback
                    io_data_r = misc_out_reg;
                end
                PORT_STATUS1: begin
                    // Simplified status register 1 (0x3DA):
                    // bit 3: VSYNC status
                    // bit 4: HSYNC status
                    io_data_r = {
                        3'b000,
                        ~vga_hsync, // bit 4: HSYNC active low -> 1 indicates sync active
                        ~vga_vsync, // bit 3: VSYNC active low -> 1 indicates sync active
                        3'b000
                    };
                end
                default: begin
                    // unimplemented ports return 0xFF
                    io_data_r = 8'hFF;
                end
            endcase
        end
    end

endmodule
