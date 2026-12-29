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
//  File       : isa_agent.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: ISA bus agent (driver + sequencer + monitor).
// ----------------------------------------------------------------------------
//  Description:
//  ISA bus agent (driver + sequencer + monitor)
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Encapsulate the driver, sequencer, and monitor for the ISA bus bus
//    - Provide a unified transaction stimulus and capture entry point for tests
//  Test Flow:
//    1. build_phase creates the driver, sequencer, and monitor
//    2. connect_phase connects driver.seq_item_port to the sequencer
//  Key Checkpoints:
//    - Driver and monitor are attached to the virtual interface
//    - Transactions flow from the sequencer to the driver
// ============================================================================

class isa_agent extends uvm_agent;

    isa_driver    drv;
    isa_sequencer sqr;
    isa_monitor   mon;

    `uvm_component_utils(isa_agent)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Build the monitor and, in active mode, the driver and sequencer.
    // Operation:
    //   - Drive mon from isa_monitor::type_id::create("mon", this).
    //   - Evaluate get_is_active() == UVM_ACTIVE and drive the corresponding conditional behavior.
    //   - Drive sqr from isa_sequencer::type_id::create("sqr", this).
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = isa_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            drv = isa_driver::type_id::create("drv", this);
            sqr = isa_sequencer::type_id::create("sqr", this);
        end
    endfunction

    // Verification function connect_phase: perform a verification helper operation.
    // Operation:
    //   - Evaluate get_is_active() == UVM_ACTIVE and drive the corresponding conditional behavior.
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (get_is_active() == UVM_ACTIVE)
            drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass
