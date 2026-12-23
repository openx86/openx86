// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : isa_sequencer.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ISA bus sequencer
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: ISA bus sequencer.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Provide transaction arbitration and scheduling for ISA bus verification
//    - Deliver test-generated transactions to the driver in order
//  Test Flow:
//    1. Extend uvm_sequencer and register with the factory
//    2. Instantiated by the agent and connected to the driver seq_item_port
//  Key Checkpoints:
//    - Sequences start and issue transactions normally
//    - Transaction order and priority meet expectations
// ============================================================================

class isa_sequencer extends uvm_sequencer #(isa_transaction);

    `uvm_component_utils(isa_sequencer)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

endclass
