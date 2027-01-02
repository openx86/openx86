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
//  File       : chip_8237_dma.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PC/AT 8237-compatible DMA controller with legacy and page register decode,
//  four-channel address/count state and channel 2 device transfers over the
//  master bus interface.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_addr, i_d, i_drq,
//  i_device_data, among others.
//
//  The output interface includes o_d, o_dack, o_tc, o_device_data,
//  o_master_valid, o_master_we, o_master_addr, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates current_addr, current_count, base_addr, base_count, mode,
//  page, dma16_reg, command, last_mode, request, among others.
//
//  Selection logic uses case decoding on i_addr[3:0].
//
//  Continuous assignments include o_master_we = device_mode[3:2] == 2'b01;
//  o_master_addr = {8'h00, page[LP_DEVICE_PAGE], current_addr[LP_DEVICE_CH]};
//  o_master_wdata = i_device_data; o_device_data = i_master_rdata; o_dack =
//  transfer.
//
//  Clocked updates include current_count[LP_DEVICE_CH] <= base_count[LP_DEVICE_CH];
//  current_addr[LP_DEVICE_CH] <= base_addr[LP_DEVICE_CH];
//  current_count[LP_DEVICE_CH] <= current_count[LP_DEVICE_CH] - 16'd1;
//  current_addr[LP_DEVICE_CH] <= current_addr[LP_DEVICE_CH] +
//  (device_mode[5] ? 16'hFFFF : 16'd1); device_done <= !device_mode[4].
// ============================================================================

module chip_8237_dma (
    input  logic         i_cs_n, // Chip select (active-low)
    input  logic         i_rd_n, // Read (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic [15: 0] i_addr, // Address
    input  logic [7: 0]  i_d, // Data
    output logic [7: 0]  o_d, // Data
    input  logic         i_drq, // Drq
    output logic         o_dack, // Dack
    output logic         o_tc, // Tc
    input  logic [7: 0]  i_device_data, // Device data
    output logic [7: 0]  o_device_data, // Device data
    output logic         o_master_valid, // Indicates a valid master transfer
    input  logic         i_master_ready, // Indicates readiness for master
    output logic         o_master_we, // Master write enable
    output logic [31: 0] o_master_addr, // Master address
    output logic [7: 0]  o_master_wdata, // Master write data
    input  logic [7: 0]  i_master_rdata, // Master read data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam int LP_DEVICE_CH = 2; // Device ch constant
    localparam int LP_DEVICE_PAGE = 1; // Device page constant

    logic [15: 0] current_addr  [ 0: 3];
    logic [15: 0] current_count [ 0: 3];
    logic [15: 0] base_addr     [ 0: 3];
    logic [15: 0] base_count    [ 0: 3];
    logic [ 7: 0] mode          [ 0: 3];
    logic [ 7: 0] page          [ 0:15];
    logic [ 7: 0] dma16_reg     [ 0:31];
    logic [ 7: 0] command, last_mode;
    logic [ 3: 0] request, mask, status_tc;
    logic         high_byte, rd, wr, primary_hit, page_hit, secondary_hit;
    logic [ 1: 0] channel;
    logic         count_reg, device_done, transfer;
    wire logic [ 7: 0] device_mode = mode[LP_DEVICE_CH];

    assign rd            = !i_cs_n && !i_rd_n;
    assign wr            = !i_cs_n && !i_wr_n;
    assign primary_hit   = i_addr <= 16'h000F;
    assign page_hit      = i_addr >= 16'h0080 && i_addr <= 16'h008F;
    assign secondary_hit = i_addr >= 16'h00C0 && i_addr <= 16'h00DF;
    assign channel       = i_addr[2:1];
    assign count_reg     = i_addr[0];

    assign o_master_valid = i_drq && !device_done && !command[2] && !mask[LP_DEVICE_CH] &&
                           (device_mode[3:2] == 2'b01 || device_mode[3:2] == 2'b10);
    assign o_master_we    = device_mode[3:2] == 2'b01;
    assign o_master_addr  = {8'h00, page[LP_DEVICE_PAGE], current_addr[LP_DEVICE_CH]};
    assign o_master_wdata = i_device_data;
    assign o_device_data  = i_master_rdata;
    assign transfer       = o_master_valid && i_master_ready;
    assign o_dack         = transfer;
    assign o_tc           = transfer && (current_count[LP_DEVICE_CH] == 16'd0);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int ch = 0; ch < 4; ch++) begin
                current_addr[ch]  <= 16'h0000;
                current_count[ch] <= 16'h0000;
                base_addr[ch]     <= 16'h0000;
                base_count[ch]    <= 16'h0000;
                mode[ch]          <= 8'h00;
            end
            for (int i = 0; i < 16; i++)
                page[i] <= 8'h00;
            for (int i = 0; i < 32; i++)
                dma16_reg[i] <= 8'h00;
            command     <= 8'h00;
            last_mode   <= 8'h00;
            request     <= 4'h0;
            mask        <= 4'hF;
            status_tc   <= 4'h0;
            high_byte   <= 1'b0;
            device_done <= 1'b0;
        end else begin
            if (rd && primary_hit && i_addr[3:0] <= 4'h7)
                high_byte <= !high_byte;
            if (rd && primary_hit && i_addr[3:0] == 4'h8)
                status_tc <= 4'h0;
            if (!i_drq)
                device_done <= 1'b0;
            if (transfer) begin
                if (o_tc && device_mode[4]) begin
                    current_count[LP_DEVICE_CH] <= base_count[LP_DEVICE_CH];
                    current_addr[LP_DEVICE_CH]  <= base_addr[LP_DEVICE_CH];
                end else begin
                    current_count[LP_DEVICE_CH] <= current_count[LP_DEVICE_CH] - 16'd1;
                    current_addr[LP_DEVICE_CH]  <= current_addr[LP_DEVICE_CH] +
                                                  (device_mode[5] ? 16'hFFFF : 16'd1);
                end
                if (o_tc) begin
                    status_tc[LP_DEVICE_CH] <= 1'b1;
                    request[LP_DEVICE_CH]   <= 1'b0;
                    device_done             <= !device_mode[4];
                end
            end
            if (wr) begin
                if (primary_hit && i_addr[3:0] <= 4'h7) begin
                    if (count_reg && high_byte) begin
                        current_count[channel][15:8] <= i_d;
                        base_count[channel][15:8]    <= i_d;
                    end else if (count_reg) begin
                        current_count[channel][7:0] <= i_d;
                        base_count[channel][7:0]    <= i_d;
                    end else if (high_byte) begin
                        current_addr[channel][15:8] <= i_d;
                        base_addr[channel][15:8]    <= i_d;
                    end else begin
                        current_addr[channel][7:0] <= i_d;
                        base_addr[channel][7:0]    <= i_d;
                    end
                    high_byte <= !high_byte;
                end else if (primary_hit) begin
                    case (i_addr[3:0])
                        4'h8: command           <= i_d;
                        4'h9: request[i_d[1:0]] <= i_d[2];
                        4'hA: mask[i_d[1:0]]    <= i_d[2];
                        4'hB: begin
                            mode[i_d[1:0]] <= i_d;
                            last_mode      <= i_d;
                        end
                        4'hC: high_byte <= 1'b0;
                        4'hD: begin
                            command     <= 8'h00;
                            last_mode   <= 8'h00;
                            request     <= 4'h0;
                            mask        <= 4'hF;
                            status_tc   <= 4'h0;
                            high_byte   <= 1'b0;
                            device_done <= 1'b0;
                            for (int ch = 0; ch < 4; ch++) begin
                                current_addr[ch]  <= 16'h0000;
                                current_count[ch] <= 16'h0000;
                                base_addr[ch]     <= 16'h0000;
                                base_count[ch]    <= 16'h0000;
                                mode[ch]          <= 8'h00;
                            end
                        end
                        4'hE   : mask <= 4'h0;
                        4'hF   : mask <= i_d[3:0];
                        default: ;
                    endcase
                end else if (page_hit) begin
                    page[i_addr[3:0]] <= i_d;
                end else if (secondary_hit) begin
                    dma16_reg[i_addr[4:0]] <= i_d;
                end
            end
        end
    end

    always_comb begin
        o_d = 8'hFF;
        if (rd) begin
            if (primary_hit && i_addr[3:0] <= 4'h7) begin
                if (count_reg)
                    o_d = high_byte ? current_count[channel][15:8] : current_count[channel][7:0];
                else
                    o_d = high_byte ? current_addr[channel][15:8] : current_addr[channel][7:0];
            end else if (primary_hit) begin
                case (i_addr[3:0])
                    4'h8      : o_d = {request | {1'b0, i_drq, 2'b0}, status_tc};
                    4'h9      : o_d = 8'h00;
                    4'hA, 4'hF: o_d = {4'h0, mask};
                    4'hB      : o_d = last_mode;
                    default   : ;
                endcase
            end else if (page_hit) begin
                o_d = page[i_addr[3:0]];
            end else if (secondary_hit) begin
                o_d = dma16_reg[i_addr[4:0]];
            end
        end
    end

endmodule
