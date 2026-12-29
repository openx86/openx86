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
//  File       : pit_coverage.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Functional coverage for chip_8254_pit.
// ----------------------------------------------------------------------------
//  Description:
//  Functional coverage for chip_8254_pit
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Collect functional coverage for chip_8254_pit to quantify verification completeness
//    - Define coverpoints for register access types, transaction directions, and other key scenarios
//  Test Flow:
//    1. Define a covergroup describing the register/transaction combinations to cover
//    2. Call sample on each transaction from the write sampling function
//  Key Checkpoints:
//    - Coverage groups are sampled correctly as transactions occur
//    - Coverage data can be used to assess verification convergence
// ============================================================================

class pit_coverage extends uvm_subscriber #(isa_transaction);

    `uvm_component_utils(pit_coverage)

    // Functional coverage group cg_pit_access collecting design/verification coverage points.
    covergroup cg_pit_access;
        CH: coverpoint item.addr[1:0] {
            bins cnt0  = {2'h0};
            bins cnt1  = {2'h1};
            bins cnt2  = {2'h2};
            bins ctrl  = {2'h3};
        }
        RW: coverpoint item.read {
            bins read  = {1};
            bins write = {0};
        }
        CTRL_CH: coverpoint item.data[7:6]
            iff (!item.read && item.addr[1:0] == 2'd3 && item.data[7:6] != 2'd3 && item.data[5:4] != 2'd0) {
            bins channels[] = {[0:2]};
        }
        FORMAT: coverpoint item.data[5:4]
            iff (!item.read && item.addr[1:0] == 2'd3 && item.data[7:6] != 2'd3 && item.data[5:4] != 2'd0) {
            bins formats[] = {[1:3]};
        }
        MODE: coverpoint item.data[3:1]
            iff (!item.read && item.addr[1:0] == 2'd3 && item.data[7:6] != 2'd3 && item.data[5:4] != 2'd0) {
            bins modes[] = {[0:7]};
        }
        BCD: coverpoint item.data[0]
            iff (!item.read && item.addr[1:0] == 2'd3 && item.data[7:6] != 2'd3 && item.data[5:4] != 2'd0);
        CONTROL_CROSS: cross CTRL_CH, FORMAT, MODE, BCD;
    endgroup

    isa_transaction item;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive cg_pit_access from new().
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_pit_access = new();
    endfunction

    // UVM analysis export callback: capture the observed transaction and update the reference model or coverage state.
    function void write(isa_transaction t);
        item = t;
        cg_pit_access.sample();
    endfunction

endclass
