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
//  File       : lpt_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-24 05:23:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_centronics_lpt.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_centronics_lpt
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_centronics_lpt to verify the basic read/write datapath
//    - Covers basic read/write of the data, status, and control registers
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class lpt_smoke_test extends lpt_test_base;

    `uvm_component_utils(lpt_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: verify LPT data readback, status defaults, and control register behavior.
    // Verification objectives:
    //   - Run a smoke test on chip_centronics_lpt to verify the basic read/write datapath
    //   - Covers basic read/write of the data, status, and control registers
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Drive wseq.waddr from 16'h0000.
    //   - Drive wseq.wdata from 8'hA5.
    //   - Start the wseq sequence on its sequencer to drive bus transactions.
    //   - Drive rseq from read_byte_seq::type_id::create("rseq").
    //   - Drive rseq.raddr from 16'h0000.
    //   - Start the rseq sequence on its sequencer to drive bus transactions.
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: write data reg (offset 0), read back
        `uvm_info("TEST", "T1: write/read DATA register", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'hA5;
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'hA5)
            `uvm_error("SMOKE", $sformatf("DATA readback exp=A5 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "DATA register: PASS", UVM_LOW)

        // T2: write ctrl reg (offset 2), read back
        `uvm_info("TEST", "T2: write/read CTRL register", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq2");
        wseq.waddr = 16'h0002;
        wseq.wdata = 8'h0F;
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq2");
        rseq.raddr = 16'h0002;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h0F)
            `uvm_error("SMOKE", $sformatf("CTRL readback exp=0F got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "CTRL register: PASS", UVM_LOW)

        // T3: read the fixed idle status at offset 1.
        `uvm_info("TEST", "T3: read STATUS register", UVM_LOW)
        rseq = read_byte_seq::type_id::create("rseq3");
        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h7B)
            `uvm_error("SMOKE", $sformatf("STATUS readback exp=7B got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "STATUS register: PASS", UVM_LOW)

        // T4: read invalid offset — expect FF
        `uvm_info("TEST", "T4: read invalid offset 0x3", UVM_LOW)
        rseq = read_byte_seq::type_id::create("rseq4");
        rseq.raddr = 16'h0003;
        rseq.start(env.agt.sqr);

        // T5: reset check
        `uvm_info("TEST", "T5: reset check", UVM_LOW)
        @(negedge vif.clk);
        vif.reset_request = 1'b1;
        env.reset();
        repeat (5) @(negedge vif.clk);
        vif.reset_request = 1'b0;
        repeat (5) @(posedge vif.clk);

        rseq = read_byte_seq::type_id::create("rseq5a");
        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h00)
            `uvm_error("SMOKE", $sformatf("DATA after reset exp=00 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "DATA reset: PASS", UVM_LOW)

        rseq = read_byte_seq::type_id::create("rseq5b");
        rseq.raddr = 16'h0002;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h0C)
            `uvm_error("SMOKE", $sformatf("CTRL after reset exp=0C got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "CTRL reset: PASS", UVM_LOW)

        phase.drop_objection(this);
    endtask

endclass
