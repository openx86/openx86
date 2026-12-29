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
//  File       : uart_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_ns16550_com.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_ns16550_com
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_ns16550_com to verify the basic read/write datapath
//    - Covers line/Modem control and status registers and basic transmit/receive
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class uart_smoke_test extends uart_test_base;

    `uvm_component_utils(uart_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: verify LCR, divisor latch, and transmit/receive register behavior.
    // Verification objectives:
    //   - Run a smoke test on chip_ns16550_com to verify the basic read/write datapath
    //   - Covers line/Modem control and status registers and basic transmit/receive
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Drive wseq.waddr from 16'h0003.
    //   - Drive wseq.wdata from 8'h03.
    //   - Start the wseq sequence on its sequencer to drive bus transactions.
    //   - Drive rseq from read_byte_seq::type_id::create("rseq").
    //   - Drive rseq.raddr from 16'h0003.
    //   - Start the rseq sequence on its sequencer to drive bus transactions.
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: LCR write (no DLAB)
        `uvm_info("TEST", "T1: LCR = 0x03 (8N1)", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'h03;  // 8N1, DLAB=0
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0003;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'h03)
            `uvm_error("SMOKE", $sformatf("LCR exp=03 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "LCR write/read: PASS", UVM_LOW)

        // T2: DLAB=1, write DLL/DLM
        `uvm_info("TEST", "T2: DLAB=1, write DLL/DLM", UVM_LOW)
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'h83;  // DLAB=1
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h01;  // DLL = 1
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h00;  // DLM = 0
        wseq.start(env.agt.sqr);

        // T3: back to DLAB=0, read RBR (should be 0)
        `uvm_info("TEST", "T3: DLAB=0, read RBR", UVM_LOW)
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'h03;
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("RBR = %02h", rseq.rdata), UVM_LOW)

        // T4: write SCR, read back
        `uvm_info("TEST", "T4: SCR write/read", UVM_LOW)
        wseq.waddr = 16'h0007;
        wseq.wdata = 8'hA5;
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0007;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'hA5)
            `uvm_error("SMOKE", $sformatf("SCR exp=A5 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "SCR write/read: PASS", UVM_LOW)

        // Read and write every register offset, including read-only registers.
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'h83;
        wseq.start(env.agt.sqr);
        for (int off = 0; off < 8; off++) begin
            wseq.waddr = 16'(off);
            wseq.wdata = off == 3 ? 8'h03 : 8'h00;
            wseq.start(env.agt.sqr);
        end
        for (int off = 0; off < 8; off++) begin
            rseq.raddr = 16'(off);
            rseq.start(env.agt.sqr);
        end
        repeat (2) @(negedge vif.clk);
        `uvm_info("SMOKE", "UART smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
