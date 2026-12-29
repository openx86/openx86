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
//  File       : isa_driver.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: ISA bus driver (drives CPU bus cycles).
// ----------------------------------------------------------------------------
//  Description:
//  ISA bus driver (drives CPU bus cycles)
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Convert sequencer transactions into actual ISA bus bus timing
//    - Drive address/read-write/data per transaction attributes and capture read data
//  Test Flow:
//    1. build_phase obtains the virtual interface through the config DB
//    2. run_phase loops on get_next_item and calls drive_transaction
//    3. drive_transaction waits for delay, performs the bus transfer, and writes back read data
//  Key Checkpoints:
//    - Every transaction is driven correctly on the bus
//    - Read data is written back into the transaction
// ============================================================================

class isa_driver extends uvm_driver #(isa_transaction);

    virtual isa_if vif;

    `uvm_component_utils(isa_driver)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Verification function build_phase: perform a verification helper operation.
    // Operation:
    //   - Evaluate !uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif) and drive the corresponding conditional behavior.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "isa_if not set via uvm_config_db")
    endfunction

    // Fetch queued ISA transactions and drive them one at a time.
    // Verification objectives:
    //   - Convert sequencer transactions into actual ISA bus bus timing
    //   - Drive address/read-write/data per transaction attributes and capture read data
    // Key checkpoints:
    //   - Every transaction is driven correctly on the bus
    //   - Read data is written back into the transaction
    // Test sequence:
    //   - Invoke drive_transaction to apply the programmed delay, execute the bus transfer, and write back read data.
    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(req);
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask

    // Apply the programmed delay, execute the bus transfer, and write back read data.
    // Operation:
    //   - Wait for tr.delay negedge vif.clk events before proceeding.
    //   - Evaluate tr.read and drive the corresponding conditional behavior.
    task drive_transaction(isa_transaction tr);
        logic [ 7: 0] read_data;
        repeat (tr.delay) @(negedge vif.clk);
        vif.transfer(tr.addr, tr.read, tr.data, read_data);
        if (tr.read)
            tr.data = read_data;
    endtask

endclass
