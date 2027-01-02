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
//  File       : vga_graphics_adapter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  The adapter exposes a simplified VGA memory and I/O interface, including a
//  linear frame buffer and raster output.
// ----------------------------------------------------------------------------
//  Description:
//  CPU memory read and write strobes access the VRAM window. The I/O interface
//  decodes the implemented VGA register subset, including the miscellaneous
//  output and status registers. Register and mode handling determines the
//  displayed pixel interpretation.
//
//  Raster counters advance on the pixel timing enable and generate horizontal
//  and vertical synchronization. The active display coordinates select frame
//  buffer data for the RGB outputs. Clocked logic handles register writes and
//  raster progression, with active-low reset establishing the initial control
//  and timing state.
//
//  Clocked updates include mode13_read_active <= mode13_active; vga_r_mode13
//  <= mode13_read_active ? {vram_rd_data[ 7: 5], 1'b0} : 4'h0; vga_g_mode13 <=
//  mode13_read_active ? {vram_rd_data[ 4: 2], 1'b0} : 4'h0; vga_b_mode13 <=
//  mode13_read_active ? {vram_rd_data[ 1: 0], vram_rd_data[ 1: 0]} : 4'h0;
//  text_char <= vram_rd_data; text_attr_next <= vram_rd_data.
//
//  The module instantiates true_dual_port_ram (vram_inst), single_port_rom
//  (u_text_palette), vga_port (vga_port_inst) and vga_font_rom
//  (font_rom_inst).
//
//  Expand the 8-bit mode-13 palette index into 4-4-4 RGB outputs on the
//  readback path.
// ============================================================================

// VGA Graphics Adapter — VRAM window 0xA0000–0xBFFFF + VGA I/O 0x03C0–0x03DF
module vga_graphics_adapter (
    // =========================
    // CPU I/O port access
    // =========================
    input  logic         i_io_en_w, // I/O enable write
    input  logic         i_io_en_r, // I/O enable read
    input  logic [15: 0] i_io_addr, // I/O address
    input  logic [7: 0]  i_io_data_w, // I/O data write
    output logic [7: 0]  o_io_data_r, // I/O data read
    // =========================
    // CPU memory access (VRAM window)
    // =========================
    input  logic         i_mem_en_w, // Memory enable write
    input  logic         i_mem_en_r, // Memory enable read
    input  logic [19: 0] i_mem_addr, // Memory address
    input  logic [7: 0]  i_mem_data_w, // Memory data write
    output logic [7: 0]  o_mem_data_r, // Memory data read
    // =========================
    // VGA physical signals
    // =========================
    output logic         o_vga_graphics_adapter_phy_hsync, // Horizontal sync
    output logic         o_vga_graphics_adapter_phy_vsync, // Vertical sync
    output logic [3: 0]  o_vga_graphics_adapter_phy_r, // VGA red channel
    output logic [3: 0]  o_vga_graphics_adapter_phy_g, // VGA green channel
    output logic [3: 0]  o_vga_graphics_adapter_phy_b, // VGA blue channel
    // =========================
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    // ============================================================
    // VGA VRAM: one frame 640×480 byte linear buffer
    // ============================================================
    localparam int LP_VRAM_SIZE_BYTES = 640 * 480; // Video memory size bytes
    localparam int LP_VRAM_ADDR_WIDTH = $clog2(LP_VRAM_SIZE_BYTES); // Width of video memory address in bits
    localparam int LP_VRAM_DEPTH      = LP_VRAM_SIZE_BYTES; // Video memory depth

    // ============================================================
    // simplified I/O port definitions (referencing IBM VGA ports, subset implementation)
    // Implemented registers:
    //   - 0x03C2: MISC output register (lower 3 bits for display enable/disable)
    //   - 0x03DA: input status register 1 (VSYNC/HSYNC status bits)
    // Other ports reserved for future expansion.

    localparam logic [15: 0] LP_PORT_MISC_OUT  = 16'h03C2; // Port misc out constant
    localparam logic [15: 0] LP_PORT_STATUS1   = 16'h03DA; // Port status1 constant
    localparam logic [15: 0] LP_PORT_ATTR      = 16'h03C0; // Port attr constant
    localparam logic [15: 0] LP_PORT_SEQ_INDEX = 16'h03C4; // Port seq index constant
    localparam logic [15: 0] LP_PORT_SEQ_DATA  = 16'h03C5; // Port seq data constant
    localparam logic [15: 0] LP_PORT_GC_INDEX  = 16'h03CE; // Port gc index constant
    localparam logic [15: 0] LP_PORT_GC_DATA   = 16'h03CF; // Port gc data constant

    // Mode definitions
    localparam logic [ 1: 0] LP_MODE_GRAPHICS     = 2'b00; // Mode graphics encoding
    localparam logic [ 1: 0] LP_MODE_TEXT_COLOR   = 2'b01; // Mode text color encoding
    localparam logic [ 1: 0] LP_MODE_TEXT_INTENSE = 2'b10; // Mode text intense encoding
    localparam logic [ 1: 0] LP_MODE_13H          = 2'b11; // Mode 13 h encoding

    // ============================================================
    // MISC output register (lower bits control display-related switches)
    // ============================================================
    logic [ 7: 0] misc_out_reg;

    // ============================================================
    // current display mode: graphics / color text / intense text
    // ============================================================
    logic [ 4: 0] attr_index;
    logic         attr_data_phase;
    logic         display_enable;
    logic [ 7: 0] attr_mode;
    logic [ 7: 0] seq_index;
    logic [ 7: 0] seq_memory_mode;
    logic [ 7: 0] gc_index;
    logic [ 7: 0] gc_misc;

    wire logic [ 1: 0] vga_mode = gc_misc[0] ? (seq_memory_mode[3] ? LP_MODE_13H : LP_MODE_GRAPHICS) :
                                               (attr_mode[3] ? LP_MODE_TEXT_COLOR : LP_MODE_TEXT_INTENSE);

    // ============================================================
    // VRAM: true dual-port — port A CPU R/W, port B VGA scan
    // ============================================================
    logic [LP_VRAM_ADDR_WIDTH-1: 0] vram_rd_addr;
    logic [ 7: 0]                 vram_rd_data;
    wire logic [LP_VRAM_ADDR_WIDTH-1: 0] vram_cpu_addr = i_mem_addr[LP_VRAM_ADDR_WIDTH-1:0];
    logic [LP_VRAM_ADDR_WIDTH-1: 0] vram_scan_addr;
    logic [LP_VRAM_ADDR_WIDTH-1: 0] text_scan_addr;
    logic [ 7: 0]                 vram_cpu_rdata;

    assign o_mem_data_r    = vram_cpu_rdata;

    true_dual_port_ram #(
        .P_DATA_WIDTH (8),
        .P_ADDR_WIDTH (LP_VRAM_ADDR_WIDTH),
        .P_DEPTH      (LP_VRAM_DEPTH)
    ) vram_inst (
        .i_wea    (i_mem_en_w),
        .i_addra  (vram_cpu_addr),
        .i_wdataa (i_mem_data_w),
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

    logic [ 3: 0] vga_r_mode13;
    logic [ 3: 0] vga_g_mode13;
    logic [ 3: 0] vga_b_mode13;
    wire logic [15: 0] mode13_vram_addr = 16'(v_count) * 16'd320 + 16'(h_count);
    wire logic         mode13_active = (vga_mode == LP_MODE_13H) && video_active &&
                              (h_count < 10'd320) && (v_count < 10'd200);
    logic         mode13_read_active;

    assign vram_scan_addr = (vga_mode == LP_MODE_13H) ? LP_VRAM_ADDR_WIDTH'(mode13_vram_addr) :
                            ((vga_mode == LP_MODE_TEXT_COLOR) || (vga_mode == LP_MODE_TEXT_INTENSE)) ?
                            text_scan_addr : vram_rd_addr;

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

    // Fetch the next text cell during the current eight-pixel cell. The first
    // cell of each scan line is prefetched during the preceding horizontal blank.
    wire logic [ 9: 0] text_fetch_y = (h_count >= 10'd792) ?
                          ((v_count == 10'd524) ? 10'd0 : v_count + 10'd1) : v_count;
    wire logic [ 6: 0] text_fetch_col = (h_count >= 10'd792) ? 7'd0 : h_count[9: 3] + 7'd1;
    wire logic [11: 0] text_cell_index = 12'(text_fetch_y[8: 4]) * 12'd80 + 12'(text_fetch_col);
    logic [ 7: 0] text_char;
    logic [ 7: 0] text_attr_next;
    logic [ 7: 0] text_attr;
    logic [ 7: 0] text_glyph;
    logic [ 7: 0] font_data;
    logic [ 3: 0] font_row_index;
    logic [11: 0] text_rgb;

    assign text_scan_addr = LP_VRAM_ADDR_WIDTH'(19'h18000) +
                            (LP_VRAM_ADDR_WIDTH'(text_cell_index) << 1) +
                            LP_VRAM_ADDR_WIDTH'(h_count[0]);
    assign font_row_index = text_fetch_y[3: 0];

    // Attribute and glyph are ready before the next cell begins; the RAM and
    // font ROM both have synchronous read latency.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            text_char      <= 8'h00;
            text_attr_next <= 8'h00;
            text_attr      <= 8'h00;
            text_glyph     <= 8'h00;
        end else begin
            case (h_count[2: 0])
                3'd1: text_char      <= vram_rd_data;
                3'd2: text_attr_next <= vram_rd_data;
                3'd7: begin
                    text_glyph <= font_data;
                    text_attr  <= text_attr_next;
                end
                default: begin end
            endcase
        end
    end

    // Prefetch the next pixel's palette entry for the synchronous ROM.
    logic [ 4: 0] palette_addr;
    wire logic         palette_pixel_on = h_count[2: 0] == 3'd7 ? font_data[7] :
                                                                  text_glyph[3'd6 - h_count[2: 0]];
    wire logic         palette_intense = vga_mode == LP_MODE_TEXT_INTENSE;
    wire logic [ 3: 0] palette_color = h_count[2: 0] == 3'd7 ?
                           (palette_pixel_on ? text_attr_next[3: 0] : {1'b0, text_attr_next[6: 4]}) :
                           (palette_pixel_on ? text_attr[3: 0] : {1'b0, text_attr[6: 4]});
    assign palette_addr = {palette_intense && palette_pixel_on, palette_color};

    single_port_rom #(
        .P_DATA_WIDTH (12),
        .P_ADDR_WIDTH (5),
        .P_INIT_FILE  ("rtl/device/vga/vga_cga_palette.hex")
    ) u_text_palette (
        .i_addr  (palette_addr),
        .o_rdata (text_rgb),
        .clk     (clk),
        .rst_n   (rst_n)
    );

    // VGA port (graphics mode)
    vga_port #(
        .P_VRAM_ADDR_WIDTH ( LP_VRAM_ADDR_WIDTH )
    ) vga_port_inst (
        .o_vram_rd_addr (vram_rd_addr),
        .i_vram_rd_data (vram_rd_data),
        .o_vga_hsync    (o_vga_graphics_adapter_phy_hsync),
        .o_vga_vsync    (o_vga_graphics_adapter_phy_vsync),
        .o_vga_r        (vga_r_graphics),
        .o_vga_g        (vga_g_graphics),
        .o_vga_b        (vga_b_graphics),
        .o_h_count      (h_count),
        .o_v_count      (v_count),
        .o_video_active (video_active),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Character generator
    vga_font_rom font_rom_inst (
        .i_char_code (text_char),
        .i_row_index (font_row_index),
        .o_font_data (font_data),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    // Select graphics or text output according to vga_mode
    wire logic cond_video_active_and = video_active && (v_count < 10'd400);

    always_comb begin
        unique case (vga_mode)
            LP_MODE_GRAPHICS: begin
                o_vga_graphics_adapter_phy_r = vga_r_graphics;
                o_vga_graphics_adapter_phy_g = vga_g_graphics;
                o_vga_graphics_adapter_phy_b = vga_b_graphics;
            end
            LP_MODE_13H: begin
                o_vga_graphics_adapter_phy_r = vga_r_mode13;
                o_vga_graphics_adapter_phy_g = vga_g_mode13;
                o_vga_graphics_adapter_phy_b = vga_b_mode13;
            end
            LP_MODE_TEXT_COLOR, LP_MODE_TEXT_INTENSE: begin
                if (cond_video_active_and) begin
                    o_vga_graphics_adapter_phy_r = text_rgb[11: 8];
                    o_vga_graphics_adapter_phy_g = text_rgb[ 7: 4];
                    o_vga_graphics_adapter_phy_b = text_rgb[ 3: 0];
                end else begin
                    o_vga_graphics_adapter_phy_r = 4'h0;
                    o_vga_graphics_adapter_phy_g = 4'h0;
                    o_vga_graphics_adapter_phy_b = 4'h0;
                end
            end
            default: begin // undefined mode falls back to graphics
                o_vga_graphics_adapter_phy_r = vga_r_graphics;
                o_vga_graphics_adapter_phy_g = vga_g_graphics;
                o_vga_graphics_adapter_phy_b = vga_b_graphics;
            end
        endcase
        if (!display_enable) begin
            o_vga_graphics_adapter_phy_r = 4'h0;
            o_vga_graphics_adapter_phy_g = 4'h0;
            o_vga_graphics_adapter_phy_b = 4'h0;
        end
    end

    // ------------------------------------------------------------------------
    // CPU I/O port access (simplified VGA registers)
    // ------------------------------------------------------------------------

    // Latch writable registers such as MISC/mode
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            misc_out_reg    <= 8'h01;
            attr_index      <= 5'h00;
            attr_data_phase <= 1'b0;
            display_enable  <= 1'b1;
            attr_mode       <= 8'h08;
            seq_index       <= 8'h00;
            seq_memory_mode <= 8'h00;
            gc_index        <= 8'h00;
            gc_misc         <= 8'h00;
        end else begin
            if (i_io_en_r && i_io_addr == LP_PORT_STATUS1)
                attr_data_phase <= 1'b0;
            if (i_io_en_w) begin
                unique case (i_io_addr)
                    LP_PORT_MISC_OUT: begin // miscellaneous output
                        misc_out_reg <= i_io_data_w;
                    end
                    LP_PORT_ATTR: begin
                        if (!attr_data_phase) begin
                            attr_index     <= i_io_data_w[4: 0];
                            display_enable <= i_io_data_w[5];
                        end else if (attr_index == 5'h10)
                            attr_mode <= i_io_data_w;
                        attr_data_phase <= !attr_data_phase;
                    end
                    LP_PORT_SEQ_INDEX: seq_index                               <= i_io_data_w;
                    LP_PORT_SEQ_DATA : if (seq_index == 8'h04) seq_memory_mode <= i_io_data_w;
                    LP_PORT_GC_INDEX : gc_index                                <= i_io_data_w;
                    LP_PORT_GC_DATA  : if (gc_index == 8'h06) gc_misc          <= i_io_data_w;
                    default: begin
                        // other ports not yet implemented
                    end
                endcase
            end
        end
    end

    // I/O read: combinational decode of status/MISC
    wire logic cond_attr_index_eq = attr_index == 5'h10;
    wire logic cond_seq_index_eq = seq_index == 8'h04;
    wire logic cond_gc_index_eq = gc_index == 8'h06;

    always_comb begin
        o_io_data_r = 8'hFF;

        if (i_io_en_r) begin
            unique case (i_io_addr)
                LP_PORT_MISC_OUT: begin // MISC readback
                    o_io_data_r = misc_out_reg;
                end
                16'h03CC         : o_io_data_r                          = misc_out_reg;
                LP_PORT_ATTR     : o_io_data_r                          = {2'b00, display_enable, attr_index};
                16'h03C1         : if (cond_attr_index_eq) o_io_data_r = attr_mode;
                LP_PORT_SEQ_INDEX: o_io_data_r                          = seq_index;
                LP_PORT_SEQ_DATA : if (cond_seq_index_eq) o_io_data_r  = seq_memory_mode;
                LP_PORT_GC_INDEX : o_io_data_r                          = gc_index;
                LP_PORT_GC_DATA  : if (cond_gc_index_eq) o_io_data_r   = gc_misc;
                LP_PORT_STATUS1: begin
                    // Simplified status register 1 (0x3DA):
                    // bit 3: VSYNC status
                    // bit 4: HSYNC status
                    o_io_data_r = {
                        3'b000,
                        ~o_vga_graphics_adapter_phy_hsync, // bit 4: HSYNC active low -> 1 indicates sync active
                        ~o_vga_graphics_adapter_phy_vsync, // bit 3: VSYNC active low -> 1 indicates sync active
                        3'b000
                    };
                end
                default: begin
                    // unimplemented ports return 0xFF
                    o_io_data_r = 8'hFF;
                end
            endcase
        end
    end

endmodule
