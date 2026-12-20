// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : bios_scoreboard.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Scoreboard for chip_pc_bios_eeprom
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Scoreboard for chip_pc_bios_eeprom.
// ============================================================================

class bios_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(bios_scoreboard)

    localparam int LP_ROM_BYTES = 131072;
    logic [ 7: 0] ref_mem [0:LP_ROM_BYTES - 1];

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void reset();
        for (int i = 0; i < LP_ROM_BYTES; i++)
            ref_mem[i] = 8'hFF;
    endfunction

    function void preload(int addr, bit [7:0] data);
        if (addr >= 0 && addr < LP_ROM_BYTES)
            ref_mem[addr] = data;
    endfunction

    function logic [31: 0] expected_read(input logic [16: 0] offset);
        return {ref_mem[17'(offset + 17'd3)], ref_mem[17'(offset + 17'd2)],
                ref_mem[17'(offset + 17'd1)], ref_mem[offset]};
    endfunction

endclass
