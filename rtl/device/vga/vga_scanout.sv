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
//  File       : vga_scanout.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Dual-clock framebuffer scanout with line prefetch.
// ----------------------------------------------------------------------------
//  Description:
//  The pixel domain requests the next line through a toggle handshake. The
//  memory domain fetches aligned words into alternating dual-clock line
//  buffers. A missing line displays black and sets a sticky underflow flag.
//  Configuration is held stable across each frame and must be changed during
//  vertical blanking. The memory interface uses one aligned word per ready
//  handshake.
// ============================================================================

module vga_scanout #(
    parameter int P_MAX_WIDTH = 1024 // Width of maximum in bits
) (
    input  logic [31: 0] i_base, // Base
    input  logic [17: 0] i_pitch, // Pitch
    input  logic [15: 0] i_width, // Width
    input  logic [15: 0] i_height, // Height
    input  logic [2: 0]  i_format, // Format
    input  logic        i_enable, // Enables the interface
    output logic        o_mem_valid, // Indicates a valid memory transfer
    output logic [31: 0] o_mem_addr, // Memory address
    input  logic        i_mem_ready, // Indicates readiness for memory
    input  logic [31: 0] i_mem_rdata, // Memory read data
    input  logic [10: 0] i_x, // X
    input  logic [9: 0]  i_y, // Y
    input  logic        i_line_start, // Line start
    input  logic        i_active, // Active
    output logic [23: 0] o_rgb, // RGB
    output logic [7: 0]  o_index, // Index
    output logic        o_indexed, // Indexed
    output logic        o_pixel_valid, // Indicates a valid pixel transfer
    output logic        o_underflow, // Underflow
    input  logic        i_mem_clk, // Memory clock
    input  logic        i_mem_rst_n, // Memory reset (active-low)
    input  logic        i_pixel_clk, // Pixel clock
    input  logic        i_pixel_rst_n // Pixel reset (active-low)
);
    localparam int LP_PAIRS = (P_MAX_WIDTH * 4 + 11) / 8; // Pairs constant
    localparam int LP_PAIR_WIDTH = $clog2(LP_PAIRS); // Width of pair in bits
    logic [31: 0] even_mem [0:1][0:LP_PAIRS-1];
    logic [31: 0] odd_mem [0:1][0:LP_PAIRS-1];
    logic [31: 0] even_q [0:1], odd_q [0:1];
    logic request_toggle, acknowledge_toggle;
    (* async_reg = "true" *) logic request_sync1, request_sync2;
    (* async_reg = "true" *) logic ack_sync1, ack_sync2;
    (* async_reg = "true" *) logic enable_sync1, enable_sync2;
    (* async_reg = "true" *) logic [2: 0] format_sync1, format_sync2;
    (* async_reg = "true" *) logic [15: 0] height_sync1, height_sync2;
    logic [9: 0] requested_line;
    logic fetching_bank;
    logic [9: 0] bank_line [0:1];
    logic [1: 0] bank_lane [0:1];
    logic [1: 0] bank_valid;
    logic [1: 0] fetched_lane;
    logic busy;
    logic [31: 0] fetch_addr;
    logic [10: 0] word_number, word_count;
    wire logic [31: 0] line_addr = i_base + 32'(requested_line) * 32'(i_pitch);
    logic [2: 0] mem_bpp, pixel_bpp;
    logic [12: 0] byte_pos;
    wire logic [10: 0] word_pos = byte_pos[12: 2];
    logic [LP_PAIR_WIDTH-1: 0] even_addr, odd_addr;
    wire logic [1: 0] lane = byte_pos[1: 0];
    logic [2: 0] format_q;
    logic [1: 0] lane_q;
    logic bank_q, parity_q, line_ok, pixel_ok, pixel_ok_q;
    logic [7: 0] red, green, blue;

    function automatic logic [2: 0] f_bytes(input logic [2: 0] format);
        case (format)
            3'd0: return 3'd1;
            3'd1, 3'd2: return 3'd2;
            3'd3: return 3'd3;
            3'd4: return 3'd4;
            default: return 3'd0;
        endcase
    endfunction

    function automatic logic [15: 0] f_size(input logic [15: 0] pixels, input logic [2: 0] bytes_per_pixel);
        case (bytes_per_pixel)
            3'd1: return pixels;
            3'd2: return pixels << 1;
            3'd3: return pixels + (pixels << 1);
            3'd4: return pixels << 2;
            default: return 16'd0;
        endcase
    endfunction

    assign mem_bpp = f_bytes(i_format);
    assign pixel_bpp = f_bytes(format_sync2);
    wire logic [15: 0] line_bytes = f_size(i_width, mem_bpp);
    assign o_mem_valid = busy;
    assign o_mem_addr = fetch_addr + {19'd0, word_number, 2'b00};
    wire logic [15: 0] pixel_byte = f_size(16'(i_x), pixel_bpp);
    assign byte_pos = 13'(pixel_byte) + 13'(bank_lane[i_y[0]]);
    assign even_addr = LP_PAIR_WIDTH'((word_pos + 11'd1) >> 1);
    assign odd_addr = LP_PAIR_WIDTH'(word_pos >> 1);
    assign pixel_ok = enable_sync2 && i_active &&
                      (i_line_start ? (bank_valid[i_y[0]] && bank_line[i_y[0]] == i_y) : line_ok);
    wire logic [63: 0] pixel_pair = parity_q ? {even_q[bank_q], odd_q[bank_q]} :
                                               {odd_q[bank_q], even_q[bank_q]};
    wire logic [23: 0] pixel_word = 24'(pixel_pair >> {lane_q, 3'b000});
    assign o_index = pixel_word[7: 0];
    assign o_indexed = format_q == 3'd0;
    assign o_pixel_valid = pixel_ok_q;

    always_comb begin
        red = 8'h00;
        green = 8'h00;
        blue = 8'h00;
        unique case (format_q)
            3'd1: begin
                red = {pixel_word[14: 10], pixel_word[14: 12]};
                green = {pixel_word[9: 5], pixel_word[9: 7]};
                blue = {pixel_word[4: 0], pixel_word[4: 2]};
            end
            3'd2: begin
                red = {pixel_word[15: 11], pixel_word[15: 13]};
                green = {pixel_word[10: 5], pixel_word[10: 9]};
                blue = {pixel_word[4: 0], pixel_word[4: 2]};
            end
            3'd3, 3'd4: begin
                red = pixel_word[23: 16];
                green = pixel_word[15: 8];
                blue = pixel_word[7: 0];
            end
            default: begin end
        endcase
    end
    assign o_rgb = pixel_ok_q ? {red, green, blue} : 24'h000000;

    for (genvar bank = 0; bank < 2; bank++) begin : g_bank
        always_ff @(posedge i_mem_clk) begin
            if (busy && i_mem_ready && fetching_bank == 1'(bank)) begin
                if (word_number[0])
                    odd_mem[bank][LP_PAIR_WIDTH'(word_number >> 1)] <= i_mem_rdata;
                else
                    even_mem[bank][LP_PAIR_WIDTH'(word_number >> 1)] <= i_mem_rdata;
            end
        end
        always_ff @(posedge i_pixel_clk) begin
            even_q[bank] <= even_mem[bank][even_addr];
            odd_q[bank] <= odd_mem[bank][odd_addr];
        end
    end

    always_ff @(posedge i_mem_clk or negedge i_mem_rst_n) begin
        if (!i_mem_rst_n) begin
            request_sync1 <= 1'b0;
            request_sync2 <= 1'b0;
            acknowledge_toggle <= 1'b0;
            busy <= 1'b0;
            fetching_bank <= 1'b0;
            fetch_addr <= '0;
            word_number <= '0;
            word_count <= '0;
            fetched_lane <= '0;
        end else begin
            request_sync1 <= request_toggle;
            request_sync2 <= request_sync1;
            if (!busy && request_sync2 != acknowledge_toggle) begin
                fetching_bank <= requested_line[0];
                fetch_addr <= {line_addr[31: 2], 2'b00};
                fetched_lane <= line_addr[1: 0];
                word_number <= 11'd0;
                word_count <= 11'(({1'b0, line_bytes} + 17'(line_addr[1: 0]) + 17'd3) >> 2);
                busy <= i_enable && i_width != 0 && i_width <= 16'(P_MAX_WIDTH) && mem_bpp != 0;
                if (!i_enable || i_width == 0 || i_width > 16'(P_MAX_WIDTH) || mem_bpp == 0)
                    acknowledge_toggle <= request_sync2;
            end else if (busy && i_mem_ready) begin
                if (word_number + 11'd1 == word_count) begin
                    busy <= 1'b0;
                    acknowledge_toggle <= request_sync2;
                end else
                    word_number <= word_number + 11'd1;
            end
        end
    end

    always_ff @(posedge i_pixel_clk or negedge i_pixel_rst_n) begin
        if (!i_pixel_rst_n) begin
            request_toggle <= 1'b0;
            requested_line <= '0;
            ack_sync1 <= 1'b0;
            ack_sync2 <= 1'b0;
            enable_sync1 <= 1'b0;
            enable_sync2 <= 1'b0;
            format_sync1 <= '0;
            format_sync2 <= '0;
            height_sync1 <= '0;
            height_sync2 <= '0;
            bank_valid <= '0;
            bank_line[0] <= '0;
            bank_line[1] <= '0;
            bank_lane[0] <= '0;
            bank_lane[1] <= '0;
            line_ok <= 1'b0;
            pixel_ok_q <= 1'b0;
            format_q <= '0;
            lane_q <= '0;
            bank_q <= 1'b0;
            parity_q <= 1'b0;
            o_underflow <= 1'b0;
        end else begin
            ack_sync1 <= acknowledge_toggle;
            ack_sync2 <= ack_sync1;
            enable_sync1 <= i_enable;
            enable_sync2 <= enable_sync1;
            format_sync1 <= i_format;
            format_sync2 <= format_sync1;
            height_sync1 <= i_height;
            height_sync2 <= height_sync1;
            if (ack_sync2 != ack_sync1) begin
                bank_valid[requested_line[0]] <= 1'b1;
                bank_line[requested_line[0]] <= requested_line;
                bank_lane[requested_line[0]] <= fetched_lane;
            end
            if (i_line_start) begin
                line_ok <= bank_valid[i_y[0]] && bank_line[i_y[0]] == i_y;
                if (i_active)
                    bank_valid[i_y[0]] <= 1'b0;
                if (enable_sync2 && i_active && !(bank_valid[i_y[0]] && bank_line[i_y[0]] == i_y))
                    o_underflow <= 1'b1;
                if (request_toggle == ack_sync2 && enable_sync2) begin
                    if ({6'd0, i_y} + 16'd1 < height_sync2) begin
                        requested_line <= i_y + 10'd1;
                        request_toggle <= !request_toggle;
                    end else if ({6'd0, i_y} == height_sync2) begin
                        requested_line <= 10'd0;
                        request_toggle <= !request_toggle;
                    end
                end
            end
            lane_q <= lane;
            bank_q <= i_y[0];
            parity_q <= word_pos[0];
            format_q <= format_sync2;
            pixel_ok_q <= pixel_ok;
        end
    end
endmodule
