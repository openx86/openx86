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
//  File       : dma_coverage.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Functional coverage for chip_8237_dma.
// ----------------------------------------------------------------------------
//  Description:
//  Functional coverage for chip_8237_dma
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Collect functional coverage for chip_8237_dma to quantify verification completeness
//    - Define coverpoints for register access types, transaction directions, and other key scenarios
//  Test Flow:
//    1. Define a covergroup describing the register/transaction combinations to cover
//    2. Call sample on each transaction from the write sampling function
//  Key Checkpoints:
//    - Coverage groups are sampled correctly as transactions occur
//    - Coverage data can be used to assess verification convergence
// ============================================================================

class dma_coverage extends uvm_subscriber #(isa_transaction);

    `uvm_component_utils(dma_coverage)

    // Functional coverage group cg_dma_window collecting design/verification coverage points.
    covergroup cg_dma_window;
        WIN: coverpoint get_window(item.addr) {
            bins ch_addr_count = {0};
            bins ctrl          = {1};
            bins page          = {2};
            bins dma16         = {3};
        }
        RW: coverpoint item.read {
            bins read  = {1};
            bins write = {0};
        }
        DATA: coverpoint item.data {
            bins zero  = {8'h00};
            bins ones  = {8'hFF};
            bins pattern = {8'h55, 8'hAA};
            bins other = default;
        }
        WIN_X_RW: cross WIN, RW;
    endgroup

    isa_transaction item;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive cg_dma_window from new().
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_dma_window = new();
    endfunction

    // Bin a DMA register address into its functional coverage window.
    // Operation:
    //   - Evaluate a <= 16'h000F and drive the corresponding conditional behavior.
    function int get_window(bit [15:0] a);
        if (a <= 16'h000F) return (a[3:0] <= 4'h7) ? 0 : 1;
        else if (a >= 16'h0080 && a <= 16'h008F) return 2;
        else if (a >= 16'h00C0 && a <= 16'h00DF) return 3;
        else return -1;
    endfunction

    // UVM analysis export callback: capture the observed transaction and update the reference model or coverage state.
    function void write(isa_transaction t);
        item = t;
        cg_dma_window.sample();
    endfunction

endclass
