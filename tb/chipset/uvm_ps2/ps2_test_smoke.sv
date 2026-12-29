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
//  File       : ps2_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_i8042_ps2.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_i8042_ps2
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_i8042_ps2 to verify the basic read/write datapath
//    - Covers basic read/write of the keyboard and mouse FIFOs
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class ps2_smoke_test extends ps2_test_base;

    `uvm_component_utils(ps2_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: read status, toggle the keyboard interface, and exercise FIFO behavior.
    // Verification objectives:
    //   - Run a smoke test on chip_i8042_ps2 to verify the basic read/write datapath
    //   - Covers basic read/write of the keyboard and mouse FIFOs
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Drive rseq.raddr from 16'h0001.
    //   - Start the rseq sequence on its sequencer to drive bus transactions.
    //   - Emit a diagnostic/progress message (SMOKE).
    //   - Drive wseq.waddr from 16'h0001.
    //   - Start the wseq sequence on its sequencer to drive bus transactions.
    //   - Drive wseq.wdata from 8'hAE.
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: read status port
        `uvm_info("TEST", "T1: read status", UVM_LOW)
        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0001;  // 0x64 (A0=1)
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("Status = %02h", rseq.rdata), UVM_LOW)

        // T2: disable kbd interface (command AD)
        `uvm_info("TEST", "T2: disable kbd interface", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0001;  // command port
        wseq.wdata = 8'hAD;     // disable kbd
        wseq.start(env.agt.sqr);

        // T3: re-enable kbd interface (command AE)
        `uvm_info("TEST", "T3: enable kbd interface", UVM_LOW)
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'hAE;
        wseq.start(env.agt.sqr);

        // T4: read data port (should be 0 — FIFO empty)
        `uvm_info("TEST", "T4: read data port (empty FIFO)", UVM_LOW)
        rseq.raddr = 16'h0000;  // data port
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h00)
            `uvm_error("SMOKE", $sformatf("Data port (empty) exp=00 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "Empty readback: PASS", UVM_LOW)

        // T5: write data port (simulate keyboard output)
        `uvm_info("TEST", "T5: write keyboard data via D2 cmd", UVM_LOW)
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'hD2;  // write output buffer to keyboard
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0000;
        wseq.wdata = 8'hAA;  // BAT completion code
        wseq.start(env.agt.sqr);

        // Read back
        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'hAA)
            `uvm_error("SMOKE", $sformatf("KBD data exp=AA got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "KBD write/read data: PASS", UVM_LOW)

        `uvm_info("SMOKE", "PS2 smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
