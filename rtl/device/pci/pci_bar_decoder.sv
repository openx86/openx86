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
//  File       : pci_bar_decoder.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI memory and I/O BAR address decoding.
// ----------------------------------------------------------------------------
//  Description:
//  Compares an access address against the programmed BAR bases and their size
//  masks. Command bits gate memory and I/O responses. Expansion ROM decoding
//  also requires its enable bit. Outputs are combinational and the caller
//  must resolve overlapping targets.
// ============================================================================
module pci_bar_decoder #(
    parameter logic [191: 0] P_BAR_MASKS = 192'h0, // Bar masks
    parameter logic [  5: 0] P_BAR_IO = 6'h00, // Bar I/O
    parameter logic [ 31: 0] P_ROM_MASK = 32'h0000_0000 // ROM mask
) (
    input  logic          i_valid, // Indicates a valid transfer
    input  logic          i_io, // I/O
    input  logic [31: 0]  i_addr, // Address
    input  logic [ 2: 0]  i_command, // Command
    input  logic [191: 0] i_bar_base, // Bar base
    input  logic [31: 0]  i_rom_base, // ROM base
    input  logic          i_rom_enable, // Enables ROM
    output logic [ 5: 0]  o_bar_hit, // Bar hit
    output logic          o_rom_hit // ROM hit
);

    for (genvar index = 0; index < 6; index++) begin : g_bar
        assign o_bar_hit[index] = i_valid && (P_BAR_MASKS[index * 32 +: 32] != 32'h0) &&
                                  (i_io == P_BAR_IO[index]) &&
                                  (i_io ? i_command[0] : i_command[1]) &&
                                  ((i_addr & P_BAR_MASKS[index * 32 +: 32]) ==
                                   i_bar_base[index * 32 +: 32]);
    end

    assign o_rom_hit = i_valid && !i_io && i_command[1] && i_rom_enable &&
                       (P_ROM_MASK != 32'h0) && ((i_addr & P_ROM_MASK) == i_rom_base);
endmodule
