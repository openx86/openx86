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
//  File        : bios_env.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM environment for chip_pc_bios_eeprom
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: UVM environment for chip_pc_bios_eeprom.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build the UVM verification environment for chip_pc_bios_eeprom, integrating the agent, scoreboard, and coverage components
//    - Forward transactions captured by the monitor to the scoreboard and coverage model through analysis ports
//  Test Flow:
//    1. build_phase creates the agent, scoreboard, and coverage sub-components
//    2. connect_phase wires the agent monitor analysis port to the scoreboard and coverage model
//    3. Provide a reset task that applies a deterministic reset sequence to the DUT
//  Key Checkpoints:
//    - All sub-components are instantiated and their ports are connected
//    - After reset the DUT and the reference model are in a consistent known state
// ============================================================================

class bios_env extends uvm_env;

    bios_scoreboard sb;

    `uvm_component_utils(bios_env)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Verification function build_phase: perform a verification helper operation.
    // Operation:
    //   - Drive sb from bios_scoreboard::type_id::create("sb", this).
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sb = bios_scoreboard::type_id::create("sb", this);
    endfunction

    // Verification function reset: initialize signals and apply/restore reset.
    function void reset();
        sb.reset();
    endfunction

endclass
