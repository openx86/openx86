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
//  File       : pci_host_bridge.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI configuration mechanism one and host bridge registers.
// ----------------------------------------------------------------------------
//  Description:
//  The port address latch selects a configuration function and dword. Byte
//  enables and data are shifted into configuration lanes. The host owns its
//  PAM registers and forwards other functions to the configuration fabric.
//  Reads are combinational and writes commit on the rising edge.
// ============================================================================
module pci_host_bridge (
    input  logic         i_cs_n, // Chip select (active-low)
    input  logic         i_rd_n, // Read (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic [ 2: 0] i_port, // Port
    input  logic [ 3: 0] i_be_n, // Byte enable (active-low)
    input  logic [31: 0] i_wdata, // Write data
    output logic [31: 0] o_rdata, // Read data
    output logic         o_cfg_valid, // Indicates a valid configuration transfer
    output logic         o_cfg_write, // Configuration write
    output logic [23: 0] o_cfg_addr, // Configuration address
    output logic [ 3: 0] o_cfg_be, // Configuration byte enable
    output logic [31: 0] o_cfg_wdata, // Configuration write data
    input  logic [31: 0] i_cfg_rdata, // Configuration read data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    logic [31: 0] cfg_addr;
    logic [ 7: 0] pam [0:6];
    wire logic [ 3: 0] port_be = (~i_be_n) << i_port[1: 0];
    wire logic [31: 0] port_wdata = i_wdata << {i_port[1: 0], 3'b000};
    logic [31: 0] host_rdata;
    wire logic         host_sel = cfg_addr[31] && (cfg_addr[23: 8] == 16'h0000);
    wire logic         cfg_data_sel = !i_cs_n && i_port[2] && cfg_addr[31];
    wire logic         port_write = !i_cs_n && !i_wr_n;

    assign o_cfg_valid = cfg_data_sel && !host_sel;
    assign o_cfg_write = o_cfg_valid && !i_wr_n;
    assign o_cfg_addr  = {cfg_addr[23: 8], cfg_addr[7: 2], 2'b00};
    assign o_cfg_be    = port_be;
    assign o_cfg_wdata = port_wdata;
    wire logic [31: 0] port_rdata = !i_port[2] ? cfg_addr :
                         !cfg_addr[31] ? 32'hFFFF_FFFF :
                         host_sel ? host_rdata : i_cfg_rdata;
    assign o_rdata = (!i_cs_n && !i_rd_n) ?
                     (port_rdata >> {i_port[1: 0], 3'b000}) : 32'hFFFF_FFFF;

    always_comb begin
        host_rdata = 32'h0000_0000;
        unique case (cfg_addr[7: 2])
            6'h00  : host_rdata = 32'h1237_8086;
            6'h02  : host_rdata = 32'h0600_0000;
            6'h0B  : host_rdata = 32'h1100_1AF4;
            6'h16  : host_rdata = {pam[2], pam[1], pam[0], 8'h00};
            6'h17  : host_rdata = {pam[6], pam[5], pam[4], pam[3]};
            default: host_rdata = 32'h0000_0000;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cfg_addr <= 32'h0000_0000;
            pam[0]   <= 8'h10;
            pam[1]   <= 8'h11;
            pam[2]   <= 8'h11;
            pam[3]   <= 8'h11;
            pam[4]   <= 8'h11;
            pam[5]   <= 8'h11;
            pam[6]   <= 8'h11;
        end else if (port_write) begin
            if (!i_port[2]) begin
                for (int lane = 0; lane < 4; lane++) begin
                    if (port_be[lane])
                        cfg_addr[lane * 8 +: 8] <= port_wdata[lane * 8 +: 8];
                end
                cfg_addr[1: 0] <= 2'b00;
                cfg_addr[30: 24] <= 7'h00;
            end else if (host_sel) begin
                if (cfg_addr[7: 2] == 6'h16) begin
                    for (int lane = 1; lane < 4; lane++) begin
                        if (port_be[lane])
                            pam[lane - 1] <= port_wdata[lane * 8 +: 8];
                    end
                end else if (cfg_addr[7: 2] == 6'h17) begin
                    for (int lane = 0; lane < 4; lane++) begin
                        if (port_be[lane])
                            pam[lane + 3] <= port_wdata[lane * 8 +: 8];
                    end
                end
            end
        end
    end
endmodule
