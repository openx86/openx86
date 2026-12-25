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
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_pc_bios_eeprom and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class bios_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(bios_scoreboard)

    localparam int LP_ROM_BYTES = 131072;
    logic [ 7: 0] ref_mem [0:LP_ROM_BYTES - 1];

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Verification function reset: initialize signals and apply/restore reset.
    // Operation:
    //   - Iterate over int i = 0; i < LP_ROM_BYTES; i++ to apply/check each directed vector or index.
    function void reset();
        for (int i = 0; i < LP_ROM_BYTES; i++)
            ref_mem[i] = 8'hFF;
    endfunction

    // Verification function preload: perform a verification helper operation.
    // Operation:
    //   - Evaluate addr >= 0 && addr < LP_ROM_BYTES and drive the corresponding conditional behavior.
    function void preload(int addr, bit [7:0] data);
        if (addr >= 0 && addr < LP_ROM_BYTES)
            ref_mem[addr] = data;
    endfunction

    function void write_word(input logic [16: 0] offset, input logic [31: 0] data);
        for (int lane = 0; lane < 4; lane++)
            ref_mem[17'(offset + 17'(lane))] = data[lane * 8 +: 8];
    endfunction

    // Verification function function: perform a verification helper operation.
    function logic [31: 0] expected_read(input logic [16: 0] offset);
        return {ref_mem[17'(offset + 17'd3)], ref_mem[17'(offset + 17'd2)],
                ref_mem[17'(offset + 17'd1)], ref_mem[offset]};
    endfunction

endclass
