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
//  File       : dma_test_stress.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Stress test for chip_8237_dma.
// ----------------------------------------------------------------------------
//  Description:
//  Stress test for chip_8237_dma
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a stress test on chip_8237_dma to verify stability under continuous random traffic
//    - Increase transaction count and address range to expose state-machine corner cases
//  Test Flow:
//    1. run_phase resets the DUT and waits for reset release
//    2. Create a random sequence, set the transaction count and address range, and start it on the sequencer
//    3. The scoreboard checks continuously; results are summarized after the sequence ends
//  Key Checkpoints:
//    - No comparison errors occur throughout the large random transaction run
//    - The DUT does not degrade under sustained stress
// ============================================================================

class dma_stress_test extends dma_test_base;

    `uvm_component_utils(dma_stress_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Stress test: drive 300 randomized DMA register cycles.
    // Verification objectives:
    //   - Run a stress test on chip_8237_dma to verify stability under continuous random traffic
    //   - Increase transaction count and address range to expose state-machine corner cases
    // Key checkpoints:
    //   - No comparison errors occur throughout the large random transaction run
    //   - The DUT does not degrade under sustained stress
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (STRESS).
    //   - Start the sseq sequence on its sequencer to drive bus transactions.
    //   - Drop the UVM phase objection so the current phase can complete.
    task run_phase(uvm_phase phase);
        random_stress_seq sseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        `uvm_info("STRESS", "Starting 300 random DMA cycles", UVM_LOW)
        sseq = random_stress_seq::type_id::create("sseq");
        sseq.num_cycles = 300;
        sseq.addr_range = 256;
        sseq.start(env.agt.sqr);

        phase.drop_objection(this);
    endtask

endclass
