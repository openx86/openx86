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
//  File       : isa_sequencer.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: ISA bus sequencer.
// ----------------------------------------------------------------------------
//  Description:
//  ISA bus sequencer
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
