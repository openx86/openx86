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
//  File       : pci_config_function.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Type zero PCI function configuration registers.
// ----------------------------------------------------------------------------
//  Description:
//  The parameterized register bank implements command enables, sticky error
//  status, byte writes, BAR alignment masks and an optional expansion ROM.
//  Writing all ones to a BAR reads back its size mask. BAR outputs reflect
//  the programmed address. Writes take one rising edge and reads are
//  combinational.
// ============================================================================
module pci_config_function #(
    parameter logic [2: 0] P_COMMAND_RESET = 3'b000, // Command reset
    parameter logic [15: 0] P_VENDOR_ID = 16'hFFFF, // Vendor id
    parameter logic [15: 0] P_DEVICE_ID = 16'h0000, // Device id
    parameter logic [23: 0] P_CLASS_CODE = 24'h000000, // Class code
    parameter logic [ 7: 0] P_REVISION = 8'h00, // Revision
    parameter logic [15: 0] P_SUBSYSTEM_VENDOR = 16'h0000, // Subsystem vendor
    parameter logic [15: 0] P_SUBSYSTEM_ID = 16'h0000, // Subsystem id
    parameter logic [ 7: 0] P_INTERRUPT_PIN = 8'h00, // Interrupt pin
    parameter logic [191: 0] P_BAR_MASKS = 192'h0, // Bar masks
    parameter logic [ 5: 0] P_BAR_IO = 6'h00, // Bar I/O
    parameter logic [ 5: 0] P_BAR_PREFETCH = 6'h00, // Bar prefetch
    parameter logic [7: 0] P_INTERRUPT_LINE_RESET = 8'h00, // Interrupt line reset
    parameter logic [31: 0] P_ROM_MASK = 32'h0000_0000 // ROM mask
) (
    input  logic          i_select, // Select
    input  logic          i_write, // Write
    input  logic [ 5: 0]  i_reg, // Register
    input  logic [ 3: 0]  i_be, // Byte enable
    input  logic [31: 0]  i_wdata, // Write data
    input  logic [15: 0]  i_status_set, // Status set
    input  logic          i_interrupt, // Interrupt
    output logic [31: 0]  o_rdata, // Read data
    output logic [ 2: 0]  o_command, // Command
    output logic [191: 0] o_bar_base, // Bar base
    output logic [31: 0]  o_rom_base, // ROM base
    output logic          o_rom_enable, // Enables ROM
    output logic [ 7: 0]  o_interrupt_line, // Interrupt line
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);

    localparam logic [15: 0] LP_STATUS_W1C = 16'hF900; // Status w1 c constant

    logic [15: 0] command;
    logic [15: 0] status;
    logic [31: 0] bar [0:5];
    logic [ 5: 0] bar_probe;
    logic [31: 0] rom;
    logic         rom_enable;
    logic         rom_probe;
    logic [ 7: 0] interrupt_line;
    logic [ 7: 0] cache_line;
    logic [ 7: 0] latency;
    logic [31: 0] byte_mask;
    wire logic [31: 0] write_masked = i_wdata & byte_mask;

    for (genvar lane = 0; lane < 4; lane++) begin : g_byte_mask
        assign byte_mask[lane * 8 +: 8] = {8{i_be[lane]}};
    end
    for (genvar index = 0; index < 6; index++) begin : g_bar_output
        assign o_bar_base[index * 32 +: 32] = bar[index];
    end
    assign o_command        = command[2: 0];
    assign o_rom_base       = rom;
    assign o_rom_enable     = rom_enable;
    assign o_interrupt_line = interrupt_line;

    always_comb begin
        o_rdata = 32'h0000_0000;
        if (i_select) begin
            unique case (i_reg)
                6'h00: o_rdata = {P_DEVICE_ID, P_VENDOR_ID};
                6'h01: o_rdata = {status | (i_interrupt ? 16'h0008 : 16'h0000), command};
                6'h02: o_rdata = {P_CLASS_CODE, P_REVISION};
                6'h03: o_rdata = {16'h0000, latency, cache_line};
                6'h0B: o_rdata = {P_SUBSYSTEM_ID, P_SUBSYSTEM_VENDOR};
                6'h0C: o_rdata = P_ROM_MASK == 32'h0000_0000 ? 32'h0 :
                                 rom_probe ? P_ROM_MASK : rom | {31'h0, rom_enable};
                6'h0F: o_rdata = {16'h0000, P_INTERRUPT_PIN, interrupt_line};
                default: begin
                    for (int index = 0; index < 6; index++) begin
                        if (i_reg == 6'(index + 4)) begin
                            if (P_BAR_MASKS[index * 32 +: 32] != 32'h0) begin
                                o_rdata = bar_probe[index] ? P_BAR_MASKS[index * 32 +: 32] : bar[index];
                                if (P_BAR_IO[index])
                                    o_rdata = o_rdata | 32'h0000_0001;
                                else if (P_BAR_PREFETCH[index])
                                    o_rdata = o_rdata | 32'h0000_0008;
                            end
                        end
                    end
                end
            endcase
        end else begin
            o_rdata = 32'hFFFF_FFFF;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            command        <= {13'h0000, P_COMMAND_RESET};
            status         <= 16'h0000;
            cache_line     <= 8'h00;
            latency        <= 8'h00;
            interrupt_line <= P_INTERRUPT_LINE_RESET;
            rom            <= 32'h0000_0000;
            rom_enable     <= 1'b0;
            rom_probe      <= 1'b0;
            bar_probe      <= 6'h00;
            for (int index = 0; index < 6; index++)
                bar[index] <= 32'h0000_0000;
        end else begin
            status <= status | (i_status_set & LP_STATUS_W1C);
            if (i_select && i_write) begin
                unique case (i_reg)
                    6'h01: begin
                        if (i_be[0])
                            command <= {13'h0000, i_wdata[2: 0]};
                        status <= (status & ~(write_masked[31:16] & LP_STATUS_W1C)) |
                                  (i_status_set & LP_STATUS_W1C);
                    end
                    6'h03: begin
                        if (i_be[0])
                            cache_line <= i_wdata[7: 0];
                        if (i_be[1])
                            latency <= i_wdata[15: 8];
                    end
                    6'h0C: begin
                        if (P_ROM_MASK != 32'h0) begin
                            if ((i_be == 4'hF) && (i_wdata[31:1] == 31'h7FFF_FFFF)) begin
                                rom_probe <= 1'b1;
                            end else begin
                                rom_probe <= 1'b0;
                                rom <= ((rom & ~byte_mask) | write_masked) & P_ROM_MASK;
                                if (i_be[0])
                                    rom_enable <= i_wdata[0];
                            end
                        end
                    end
                    6'h0F: begin
                        if (i_be[0])
                            interrupt_line <= i_wdata[7: 0];
                    end
                    default: begin
                        for (int index = 0; index < 6; index++) begin
                            if (i_reg == 6'(index + 4)) begin
                                if ((i_be == 4'hF) && (i_wdata == 32'hFFFF_FFFF)) begin
                                    bar_probe[index] <= 1'b1;
                                end else begin
                                    bar_probe[index] <= 1'b0;
                                    bar[index] <= ((bar[index] & ~byte_mask) | write_masked) &
                                                  P_BAR_MASKS[index * 32 +: 32] &
                                                  (P_BAR_IO[index] ? 32'hFFFF_FFFC : 32'hFFFF_FFF0);
                                end
                            end
                        end
                    end
                endcase
            end
        end
    end
endmodule
