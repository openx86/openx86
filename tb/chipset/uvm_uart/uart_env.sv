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
//  File        : uart_env.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM environment for chip_ns16550_com
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: UVM environment for chip_ns16550_com.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build the UVM verification environment for chip_ns16550_com, integrating the agent, scoreboard, and coverage components
//    - Forward transactions captured by the monitor to the scoreboard and coverage model through analysis ports
//  Test Flow:
//    1. build_phase creates the agent, scoreboard, and coverage sub-components
//    2. connect_phase wires the agent monitor analysis port to the scoreboard and coverage model
//    3. Provide a reset task that applies a deterministic reset sequence to the DUT
//  Key Checkpoints:
//    - All sub-components are instantiated and their ports are connected
//    - After reset the DUT and the reference model are in a consistent known state
// ============================================================================

class uart_env extends uvm_env;

    isa_agent     agt;
    uart_scoreboard sb;
    uart_coverage  cov;

    `uvm_component_utils(uart_env)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Build the ISA agent, UART scoreboard, and coverage collector.
    // Operation:
    //   - Drive agt from isa_agent::type_id::create("agt", this).
    //   - Drive sb from uart_scoreboard::type_id::create("sb", this).
    //   - Drive cov from uart_coverage::type_id::create("cov", this).
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = isa_agent::type_id::create("agt", this);
        sb  = uart_scoreboard::type_id::create("sb", this);
        cov = uart_coverage::type_id::create("cov", this);
    endfunction

    // Verification function connect_phase: perform a verification helper operation.
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.mon_ap.connect(sb.mon_export);
        agt.mon.mon_ap.connect(cov.analysis_export);
    endfunction

    // Verification function reset: initialize signals and apply/restore reset.
    function void reset();
        sb.reset();
    endfunction

endclass
