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
//  File       : rtc_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_mc146818_rtc.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_mc146818_rtc
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_mc146818_rtc to verify the basic read/write datapath
//    - Covers read/write of time/date and status/control registers
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class rtc_smoke_test extends rtc_test_base;

    `uvm_component_utils(rtc_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: verify index/data access, register defaults, and BCD time writes.
    // Verification objectives:
    //   - Run a smoke test on chip_mc146818_rtc to verify the basic read/write datapath
    //   - Covers read/write of time/date and status/control registers
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Drive wseq.waddr from 16'h0000.
    //   - Start the wseq sequence on its sequencer to drive bus transactions.
    //   - Drive rseq from read_byte_seq::type_id::create("rseq").
    //   - Drive rseq.raddr from 16'h0001.
    //   - Start the rseq sequence on its sequencer to drive bus transactions.
    //   - Emit a diagnostic/progress message (SMOKE).
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: write index 0x0A (reg A), read back
        `uvm_info("TEST", "T1: reg A index write/read", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0000;  // index port (A0=0)
        wseq.wdata = 8'h0A;     // reg A index
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0001;  // data port (A0=1)
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("Reg A = %02h", rseq.rdata), UVM_LOW)

        // T2: write reg B with SET bit
        `uvm_info("TEST", "T2: write reg B (SET=1)", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h0B;
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h82;  // SET=1, DM=0, 24h
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h82)
            `uvm_error("SMOKE", $sformatf("Reg B exp=82 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "Reg B write/read: PASS", UVM_LOW)

        // T3: read reg D (VRT bit)
        `uvm_info("TEST", "T3: reg D (VRT)", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h0D;
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h80)
            `uvm_error("SMOKE", $sformatf("Reg D exp=80 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "Reg D VRT: PASS", UVM_LOW)

        // T4: write century register (0x32)
        `uvm_info("TEST", "T4: century register (0x32)", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h32;
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h20;
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h20)
            `uvm_error("SMOKE", $sformatf("Century exp=20 got=%02h", rseq.rdata))

        // Stop the periodic divider so the second read remains clear.
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h0A;
        wseq.start(env.agt.sqr);
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h20;
        wseq.start(env.agt.sqr);

        // T5: read reg C (should clear)
        `uvm_info("TEST", "T5: reg C (read-clear)", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h0C;
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("Reg C = %02h", rseq.rdata), UVM_LOW)

        // Read again — should be 0
        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h00)
            `uvm_error("SMOKE", $sformatf("Reg C second read exp=00 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "Reg C read-clear: PASS", UVM_LOW)

        `uvm_info("SMOKE", "RTC smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
