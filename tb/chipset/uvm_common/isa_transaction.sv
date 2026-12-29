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
//  File       : isa_transaction.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: ISA bus transaction (read/write sequence
//  item).
// ----------------------------------------------------------------------------
//  Description:
//  ISA bus transaction (read/write sequence item)
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Define the bus transaction item for ISA bus
//    - Encapsulate address, read/write direction, data, and delay attributes
//  Test Flow:
//    1. Extend uvm_sequence_item and register with the factory
//    2. Initialize fields in new and add constraints as needed
//  Key Checkpoints:
//    - Fields cover all essential elements of the bus protocol
//    - Transactions can be serialized correctly by driver and monitor
// ============================================================================

class isa_transaction extends uvm_sequence_item;

    rand bit [15: 0] addr;
    rand bit [ 7: 0] data;
    rand bit         read;
    rand int         delay;

    constraint c_delay {
        delay inside {[0: 10]};
    }

    `uvm_object_utils_begin(isa_transaction)
        `uvm_field_int(addr,  UVM_DEFAULT)
        `uvm_field_int(data,  UVM_DEFAULT)
        `uvm_field_int(read,  UVM_DEFAULT)
        `uvm_field_int(delay, UVM_DEFAULT)
    `uvm_object_utils_end

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name = "isa_transaction");
        super.new(name);
    endfunction

endclass
