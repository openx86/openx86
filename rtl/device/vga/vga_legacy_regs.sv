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
//  File       : vga_legacy_regs.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA legacy register and DAC interface.
// ----------------------------------------------------------------------------
//  Description:
//  The indexed sequencer, graphics, CRTC and attribute registers share a byte
//  I/O interface. Status reads reset the attribute flip flop. DAC accesses
//  advance through RGB components and stall reads for one cycle. The display
//  palette is read synchronously. Palette storage is initialized by firmware
//  before use.
// ============================================================================
module vga_legacy_regs (
    input  logic           i_valid, // Indicates a valid transfer
    input  logic           i_write, // Write
    input  logic [ 15: 0]  i_addr, // Address
    input  logic [  7: 0]  i_wdata, // Write data
    input  logic           i_hblank, // Hblank
    input  logic           i_vretrace, // Vretrace
    input  logic [  7: 0]  i_palette_index, // Palette index
    output logic           o_ready, // Indicates readiness for a transfer
    output logic [  7: 0]  o_rdata, // Read data
    output logic [ 39: 0]  o_seq, // Seq
    output logic [ 71: 0]  o_gc, // Gc
    output logic [199: 0]  o_crtc, // Crtc
    output logic [167: 0]  o_attr, // Attr
    output logic [  7: 0]  o_misc, // Misc
    output logic [  7: 0]  o_dac_mask, // Dac mask
    output logic [ 17: 0]  o_palette_rgb, // Palette RGB
    output logic           o_display_enable, // Enables display
    input  logic           i_palette_clk, // Palette clock
    input  logic           clk, // Module clock
    input  logic           rst_n // Active-low reset
);

    logic [7: 0] seq [0:4];
    logic [7: 0] gc [0:8];
    logic [7: 0] crtc [0:24];
    logic [7: 0] attr [0:20];
    logic [7: 0] palette_read_index;
    logic [7: 0] palette_write_index;
    logic [7: 0] seq_index;
    logic [7: 0] gc_index;
    logic [7: 0] crtc_index;
    logic [4: 0] attr_index;
    logic [1: 0] read_component;
    logic [1: 0] write_component;
    logic [7: 0] misc;
    logic [7: 0] feature;
    logic [7: 0] dac_mask;
    logic [17: 0] palette [0:255];
    logic [17: 0] dac_read_q;
    logic attr_data_phase;
    logic display_enable;
    logic dac_read_mode;
    logic dac_pending;
    wire logic color_ports = misc[0];
    wire logic status_sel = i_addr == (color_ports ? 16'h03DA : 16'h03BA);
    wire logic crtc_index_sel = i_addr == (color_ports ? 16'h03D4 : 16'h03B4);
    wire logic crtc_data_sel = i_addr == (color_ports ? 16'h03D5 : 16'h03B5);
    wire logic dac_read = i_valid && !i_write && i_addr == 16'h03C9;
    wire logic accept = i_valid && o_ready;

    assign o_ready = !dac_read || dac_pending;
    assign o_misc = misc;
    assign o_dac_mask = dac_mask;
    assign o_display_enable = display_enable;

    for (genvar index = 0; index < 5; index++) begin : g_seq
        assign o_seq[index * 8 +: 8] = seq[index];
    end
    for (genvar index = 0; index < 9; index++) begin : g_gc
        assign o_gc[index * 8 +: 8] = gc[index];
    end
    for (genvar index = 0; index < 25; index++) begin : g_crtc
        assign o_crtc[index * 8 +: 8] = crtc[index];
    end
    for (genvar index = 0; index < 21; index++) begin : g_attr
        assign o_attr[index * 8 +: 8] = attr[index];
    end

    wire logic cond_i_valid_and = i_valid && !i_write;

    always_comb begin
        o_rdata = 8'hFF;
        if (cond_i_valid_and) begin
            if (crtc_index_sel)
                o_rdata = crtc_index;
            else if (crtc_data_sel)
                o_rdata = crtc_index < 8'd25 ? crtc[crtc_index[4: 0]] : 8'hFF;
            else if (status_sel)
                o_rdata = {4'b0000, i_vretrace, 2'b00, i_hblank};
            else begin
                unique case (i_addr)
                    16'h03C0: o_rdata = {2'b00, display_enable, attr_index};
                    16'h03C1: o_rdata = attr_index < 5'd21 ? attr[attr_index] : 8'hFF;
                    16'h03C4: o_rdata = seq_index;
                    16'h03C5: o_rdata = seq_index < 8'd5 ? seq[seq_index[2: 0]] : 8'hFF;
                    16'h03C6: o_rdata = dac_mask;
                    16'h03C7: o_rdata = dac_read_mode ? 8'h03 : 8'h00;
                    16'h03C8: o_rdata = palette_write_index;
                    16'h03C9: begin
                        unique case (read_component)
                            2'd0   : o_rdata = {2'b00, dac_read_q[17:12]};
                            2'd1   : o_rdata = {2'b00, dac_read_q[11: 6]};
                            default: o_rdata = {2'b00, dac_read_q[5: 0]};
                        endcase
                    end
                    16'h03CA: o_rdata = feature;
                    16'h03CC: o_rdata = misc;
                    16'h03CE: o_rdata = gc_index;
                    16'h03CF: o_rdata = gc_index < 8'd9 ? gc[gc_index[3: 0]] : 8'hFF;
                    default : o_rdata = 8'hFF;
                endcase
            end
        end
    end

    // Palette storage is written one six bit component at a time. Its contents
    // are initialized by the VGA BIOS before display is enabled.
    always_ff @(posedge i_palette_clk)
        o_palette_rgb <= palette[i_palette_index];

    always_ff @(posedge clk) begin
        dac_read_q <= palette[palette_read_index];
        if (accept && i_write && i_addr == 16'h03C9) begin
            unique case (write_component)
                2'd0   : palette[palette_write_index][17:12] <= i_wdata[5: 0];
                2'd1   : palette[palette_write_index][11: 6] <= i_wdata[5: 0];
                default: palette[palette_write_index][5: 0]  <= i_wdata[5: 0];
            endcase
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            seq_index <= 8'h00;
            gc_index <= 8'h00;
            crtc_index <= 8'h00;
            attr_index <= 5'h00;
            attr_data_phase <= 1'b0;
            display_enable <= 1'b0;
            misc <= 8'h00;
            feature <= 8'h00;
            dac_mask <= 8'hFF;
            palette_read_index <= 8'h00;
            palette_write_index <= 8'h00;
            read_component <= 2'd0;
            write_component <= 2'd0;
            dac_read_mode <= 1'b0;
            dac_pending <= 1'b0;
            for (int index = 0; index < 5; index++)
                seq[index] <= 8'h00;
            for (int index = 0; index < 9; index++)
                gc[index] <= 8'h00;
            for (int index = 0; index < 25; index++)
                crtc[index] <= 8'h00;
            for (int index = 0; index < 21; index++)
                attr[index] <= 8'h00;
        end else begin
            dac_pending <= dac_read && !dac_pending;
            if (accept && !i_write && status_sel)
                attr_data_phase <= 1'b0;
            if (accept && !i_write && i_addr == 16'h03C9) begin
                if (read_component == 2'd2) begin
                    read_component <= 2'd0;
                    palette_read_index <= palette_read_index + 1'b1;
                end else
                    read_component <= read_component + 1'b1;
            end
            if (accept && i_write) begin
                if (crtc_index_sel)
                    crtc_index <= i_wdata;
                else if (crtc_data_sel && crtc_index < 8'd25) begin
                    if (!crtc[17][7] || crtc_index > 8'd7)
                        crtc[crtc_index[4: 0]] <= i_wdata;
                    else if (crtc_index == 8'd7)
                        crtc[7][4] <= i_wdata[4];
                end else begin
                    unique case (i_addr)
                        16'h03C0: begin
                            if (!attr_data_phase) begin
                                attr_index <= i_wdata[4: 0];
                                display_enable <= i_wdata[5];
                            end else if (attr_index < 5'd21)
                                attr[attr_index] <= i_wdata;
                            attr_data_phase <= !attr_data_phase;
                        end
                        16'h03C2: misc                                       <= i_wdata;
                        16'h03C4: seq_index                                  <= i_wdata;
                        16'h03C5: if (seq_index < 8'd5) seq[seq_index[2: 0]] <= i_wdata;
                        16'h03C6: dac_mask                                   <= i_wdata;
                        16'h03C7: begin
                            palette_read_index <= i_wdata;
                            read_component <= 2'd0;
                            dac_read_mode <= 1'b1;
                        end
                        16'h03C8: begin
                            palette_write_index <= i_wdata;
                            write_component <= 2'd0;
                            dac_read_mode <= 1'b0;
                        end
                        16'h03C9: begin
                            if (write_component == 2'd2) begin
                                write_component <= 2'd0;
                                palette_write_index <= palette_write_index + 1'b1;
                            end else
                                write_component <= write_component + 1'b1;
                        end
                        16'h03CE: gc_index                                <= i_wdata;
                        16'h03CF: if (gc_index < 8'd9) gc[gc_index[3: 0]] <= i_wdata;
                        default: begin end
                    endcase
                    if (status_sel)
                        feature <= i_wdata;
                end
            end
        end
    end
endmodule
