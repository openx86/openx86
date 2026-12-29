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
//  File       : pci_bar_decoder_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI BAR decode test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks command gating, I/O and memory ranges, relocation and expansion ROM
//  decode.
// ============================================================================
`timescale 1ns/1ps

module pci_bar_decoder_tb;

    logic valid;
    logic io;
    logic [31: 0] addr;
    logic [2: 0] command;
    logic [191: 0] bars;
    logic [31: 0] rom;
    logic rom_enable;
    logic [5: 0] hit;
    logic rom_hit;

    pci_bar_decoder #(
        .P_BAR_MASKS ({128'h0, 32'hFFFF_FFC0, 32'hFFF0_0000}),
        .P_BAR_IO    (6'b000010),
        .P_ROM_MASK  (32'hFFFF_8000)
    ) dut (
        .i_valid      (valid),
        .i_io         (io),
        .i_addr       (addr),
        .i_command    (command),
        .i_bar_base   (bars),
        .i_rom_base   (rom),
        .i_rom_enable (rom_enable),
        .o_bar_hit    (hit),
        .o_rom_hit    (rom_hit)
    );

    task automatic check(input logic [31: 0] address,
                         input logic space,
                         input logic [2: 0] enables,
                         input logic [5: 0] expected,
                         input logic expected_rom);
        addr = address;
        io = space;
        command = enables;
        #1;
        if (hit !== expected || rom_hit !== expected_rom)
            $fatal(1, "FAIL address %h hit %h rom %b", addr, hit, rom_hit);
    endtask

    initial begin
        valid = 1'b1;
        bars = {128'h0, 32'h0000_C000, 32'hE100_0000};
        rom = 32'hD000_0000;
        rom_enable = 1'b1;
        check(32'hE10F_FFFF, 1'b0, 3'b010, 6'b000001, 1'b0);
        check(32'hE110_0000, 1'b0, 3'b010, 6'b000000, 1'b0);
        check(32'hE100_0000, 1'b0, 3'b001, 6'b000000, 1'b0);
        check(32'h0000_C03F, 1'b1, 3'b001, 6'b000010, 1'b0);
        check(32'h0000_C040, 1'b1, 3'b001, 6'b000000, 1'b0);
        check(32'hD000_7FFF, 1'b0, 3'b010, 6'b000000, 1'b1);
        rom_enable = 1'b0;
        check(32'hD000_0000, 1'b0, 3'b010, 6'b000000, 1'b0);
        bars[31: 0] = 32'hA000_0000;
        check(32'hA000_1234, 1'b0, 3'b010, 6'b000001, 1'b0);
        valid = 1'b0;
        check(32'hA000_1234, 1'b0, 3'b010, 6'b000000, 1'b0);
        $display("pci_bar_decoder_tb PASS");
        $finish;
    end
endmodule
