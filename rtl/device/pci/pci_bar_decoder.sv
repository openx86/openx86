// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : pci_bar_decoder.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : PCI memory and I/O BAR address decoding.
//  Description : Compares an access address against the programmed BAR bases and their size masks. Command bits gate memory and I/O responses. Expansion ROM decoding also requires its enable bit. Outputs are combinational and the caller must resolve overlapping targets.
// ============================================================================
module pci_bar_decoder #(
    parameter logic [191: 0] P_BAR_MASKS = 192'h0,
    parameter logic [  5: 0] P_BAR_IO = 6'h00,
    parameter logic [ 31: 0] P_ROM_MASK = 32'h0000_0000
) (
    input  logic          i_valid,
    input  logic          i_io,
    input  logic [31: 0]  i_addr,
    input  logic [ 2: 0]  i_command,
    input  logic [191: 0] i_bar_base,
    input  logic [31: 0]  i_rom_base,
    input  logic          i_rom_enable,
    output logic [ 5: 0]  o_bar_hit,
    output logic          o_rom_hit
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
