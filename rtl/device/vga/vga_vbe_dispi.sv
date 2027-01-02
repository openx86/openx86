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
//  File       : vga_vbe_dispi.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Bochs VBE register interface.
// ----------------------------------------------------------------------------
//  Description:
//  Index and data ports control the visible mode, bank and display offsets. A
//  sequential divider calculates virtual height after pitch changes. Enabling
//  a mode requests framebuffer clearing unless the no clear bit is set.
//  Register accesses wait during calculation and clearing. The caller
//  supplies clear completion.
// ============================================================================
module vga_vbe_dispi #(
    parameter int P_VRAM_BYTES = 4 * 1024 * 1024, // Video memory bytes
    parameter logic [15: 0] P_MAX_XRES = 16'd1024, // Maximum xres
    parameter logic [15: 0] P_MAX_YRES = 16'd768 // Maximum yres
) (
    input  logic          i_valid, // Indicates a valid transfer
    input  logic          i_write, // Write
    input  logic [15: 0]  i_addr, // Address
    input  logic [ 1: 0]  i_be, // Byte enable
    input  logic [15: 0]  i_wdata, // Write data
    input  logic          i_clear_done, // Clear done
    output logic          o_ready, // Indicates readiness for a transfer
    output logic [15: 0]  o_rdata, // Read data
    output logic          o_clear_request, // Clear request
    output logic          o_enabled, // Enabled
    output logic          o_lfb_enable, // Enables lfb
    output logic [15: 0]  o_xres, // Xres
    output logic [15: 0]  o_yres, // Yres
    output logic [15: 0]  o_bpp, // Bits per pixel
    output logic [15: 0]  o_bank, // Bank
    output logic [15: 0]  o_x_offset, // X offset
    output logic [15: 0]  o_y_offset, // Y offset
    output logic [17: 0]  o_pitch, // Pitch
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);

    localparam logic [15: 0] LP_ID = 16'hB0C5; // Id constant
    localparam logic [15: 0] LP_MAX_BANK = 16'((P_VRAM_BYTES >> 16) - 1); // Maximum bank constant

    typedef enum logic [1: 0] {
        ST_IDLE,
        ST_CALCULATE,
        ST_DIVIDE,
        ST_CLEAR
    } vbe_state_t;

    vbe_state_t vbe_state;
    logic [15: 0] index_reg;
    logic [15: 0] id_reg;
    logic [15: 0] xres;
    logic [15: 0] yres;
    logic [15: 0] bpp;
    logic [15: 0] enable_reg;
    logic [15: 0] bank;
    logic [15: 0] virt_width;
    logic [15: 0] virt_height;
    logic [15: 0] x_offset;
    logic [15: 0] y_offset;
    logic [17: 0] pitch;
    logic [31: 0] dividend;
    logic [31: 0] quotient;
    logic [18: 0] remainder;
    wire logic [19: 0] remainder_next = {remainder, dividend[31]};
    logic [5: 0] divide_count;
    logic [15: 0] reg_data;
    wire logic [15: 0] write_mask = {{8{i_be[1]}}, {8{i_be[0]}}};
    wire logic data_write = i_valid && i_write && o_ready && i_addr == 16'h01CF;
    wire logic caps = enable_reg[1];

    assign o_ready = vbe_state == ST_IDLE;
    assign o_clear_request = vbe_state == ST_CLEAR;
    assign o_enabled = enable_reg[0] && vbe_state != ST_CLEAR;
    assign o_lfb_enable = o_enabled && enable_reg[6];
    assign o_xres = xres;
    assign o_yres = yres;
    assign o_bpp = bpp;
    assign o_bank = bank;
    assign o_x_offset = x_offset;
    assign o_y_offset = y_offset;
    assign o_pitch = pitch;
    wire logic [15: 0] write_data = (reg_data & ~write_mask) | (i_wdata & write_mask);
    wire logic [15: 0] merged_data = (index_reg == 16'hFFFF) ? 16'h0000 : write_data;

    always_comb begin
        reg_data = 16'h0000;
        unique case (index_reg)
            16'd0  : reg_data = id_reg;
            16'd1  : reg_data = caps ? P_MAX_XRES : xres;
            16'd2  : reg_data = caps ? P_MAX_YRES : yres;
            16'd3  : reg_data = caps ? 16'd32 : bpp;
            16'd4  : reg_data = enable_reg;
            16'd5  : reg_data = bank;
            16'd6  : reg_data = virt_width;
            16'd7  : reg_data = virt_height;
            16'd8  : reg_data = x_offset;
            16'd9  : reg_data = y_offset;
            16'd10 : reg_data = 16'(P_VRAM_BYTES >> 16);
            default: reg_data = 16'hFFFF;
        endcase
    end

    wire logic cond_i_valid_and = i_valid && !i_write;
    wire logic cond_i_addr_eq = i_addr == 16'h01CE;
    wire logic cond_i_addr_eq_2 = i_addr == 16'h01CF;

    always_comb begin
        o_rdata = 16'hFFFF;
        if (cond_i_valid_and) begin
            if (cond_i_addr_eq)
                o_rdata = index_reg;
            else if (cond_i_addr_eq_2)
                o_rdata = reg_data;
        end
    end

    always_comb begin
        pitch = 18'h00000;
        unique case (bpp)
            16'd8         : pitch = {2'b00, virt_width};
            16'd15, 16'd16: pitch = {1'b0, virt_width, 1'b0};
            16'd24        : pitch = {2'b00, virt_width} + {1'b0, virt_width, 1'b0};
            16'd32        : pitch = {virt_width, 2'b00};
            default       : pitch = 18'h00000;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vbe_state <= ST_IDLE;
            index_reg <= 16'h0000;
            id_reg <= LP_ID;
            xres <= 16'h0000;
            yres <= 16'h0000;
            bpp <= 16'd8;
            enable_reg <= 16'h0000;
            bank <= 16'h0000;
            virt_width <= 16'h0000;
            virt_height <= 16'h0000;
            x_offset <= 16'h0000;
            y_offset <= 16'h0000;
            dividend <= 32'h0000_0000;
            quotient <= 32'h0000_0000;
            remainder <= 19'h00000;
            divide_count <= 6'd0;
        end else begin
            unique case (vbe_state)
                ST_CALCULATE: begin
                    if (pitch == 18'h00000) begin
                        virt_height <= 16'h0000;
                        vbe_state <= ST_IDLE;
                    end else begin
                        dividend <= 32'(P_VRAM_BYTES);
                        quotient <= 32'h0000_0000;
                        remainder <= 19'h00000;
                        divide_count <= 6'd32;
                        vbe_state <= ST_DIVIDE;
                    end
                end
                ST_DIVIDE: begin
                    dividend <= {dividend[30: 0], 1'b0};
                    if (remainder_next >= {2'b00, pitch}) begin
                        remainder <= 19'(remainder_next - {2'b00, pitch});
                        quotient <= {quotient[30: 0], 1'b1};
                    end else begin
                        remainder <= remainder_next[18: 0];
                        quotient <= {quotient[30: 0], 1'b0};
                    end
                    divide_count <= divide_count - 1'b1;
                    if (divide_count == 6'd1) begin
                        if (quotient[30: 15] != 16'h0000)
                            virt_height <= 16'hFFFF;
                        else
                            virt_height <= {quotient[14: 0], 1'b0} +
                                           16'(remainder_next >= {2'b00, pitch});
                        vbe_state <= ST_IDLE;
                    end
                end
                ST_CLEAR: if (i_clear_done) vbe_state <= ST_IDLE;
                default: begin
                    if (i_valid && i_write && o_ready && i_addr == 16'h01CE)
                        index_reg <= (index_reg & ~write_mask) | (i_wdata & write_mask);
                    if (data_write) begin
                        unique case (index_reg)
                            16'd0: if (merged_data >= 16'hB0C0 && merged_data <= LP_ID)
                                       id_reg <= merged_data;
                            16'd1: if (merged_data <= P_MAX_XRES) begin
                                xres <= merged_data;
                                virt_width <= merged_data;
                                vbe_state <= ST_CALCULATE;
                            end
                            16'd2: if (merged_data <= P_MAX_YRES) yres <= merged_data;
                            16'd3: if (merged_data == 16'd8 || merged_data == 16'd15 ||
                                       merged_data == 16'd16 || merged_data == 16'd24 ||
                                       merged_data == 16'd32) begin
                                bpp <= merged_data;
                                vbe_state <= ST_CALCULATE;
                            end
                            16'd4: begin
                                enable_reg <= merged_data & 16'h00C3;
                                if (merged_data[0] && !enable_reg[0] && !merged_data[7])
                                    vbe_state <= ST_CLEAR;
                                if (!merged_data[0]) begin
                                    bank <= 16'h0000;
                                    x_offset <= 16'h0000;
                                    y_offset <= 16'h0000;
                                end
                            end
                            16'd5: if (merged_data <= LP_MAX_BANK) bank <= merged_data;
                            16'd6: if (merged_data >= xres) begin
                                virt_width <= merged_data;
                                vbe_state <= ST_CALCULATE;
                            end
                            16'd8: x_offset <= merged_data;
                            16'd9: y_offset <= merged_data;
                            default: begin end
                        endcase
                    end
                end
            endcase
        end
    end
endmodule
