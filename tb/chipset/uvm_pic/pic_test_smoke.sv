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
//  File       : pic_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_8259_pic.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_8259_pic
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_8259_pic to verify the basic read/write datapath
//    - Covers interrupt request, mask, and priority registers
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class pic_smoke_test extends pic_test_base;

    `uvm_component_utils(pic_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: program the PIC initialization words and verify masking and vector behavior.
    // Verification objectives:
    //   - Run a smoke test on chip_8259_pic to verify the basic read/write datapath
    //   - Covers interrupt request, mask, and priority registers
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
    //   - Drive wseq.waddr from 16'h0001.
    //   - Drive wseq.wdata from 8'hF0.
    //   - Drive rseq from read_byte_seq::type_id::create("rseq").
    //   - Drive rseq.raddr from 16'h0001.
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: ICW1 (command port) -> ICW2 -> ICW4 -> READY
        `uvm_info("TEST", "T1: ICW init sequence (single, ICW4)", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0000;  // command port
        wseq.wdata = 8'b00010011;  // ICW1: ICW4=1, SNGL=1, edge
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;  // data port (now ICW2)
        wseq.wdata = 8'b00001000;  // vector base = 08h
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;  // data port (now ICW4)
        wseq.wdata = 8'b00000001;  // 8086 mode, AEOI=0
        wseq.start(env.agt.sqr);

        // Now in ST_READY

        // T2: write IMR
        `uvm_info("TEST", "T2: write IMR, read back", UVM_LOW)
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'hF0;
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0001;
        rseq.start(env.agt.sqr);
        if (rseq.rdata !== 8'hF0)
            `uvm_error("SMOKE", $sformatf("IMR readback exp=F0 got=%02h", rseq.rdata))
        else
            `uvm_info("SMOKE", "IMR write/read: PASS", UVM_LOW)

        // T3: OCW3 select IRR, read
        `uvm_info("TEST", "T3: OCW3 select IRR, read IRR", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'b00001010;  // OCW3: read IRR
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("IRR = %02h", rseq.rdata), UVM_LOW)

        // T4: OCW3 select ISR, read
        `uvm_info("TEST", "T4: OCW3 select ISR, read ISR", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'b00001011;  // OCW3: read ISR
        wseq.start(env.agt.sqr);

        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("ISR = %02h", rseq.rdata), UVM_LOW)

        // Exercise a real interrupt acknowledgement independently of INTR.
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'hFD;
        wseq.start(env.agt.sqr);
        @(negedge vif.clk);
        vif.irq_in = 8'h02;
        @(negedge vif.clk);
        vif.irq_in = 8'h00;
        if (!vif.irq_out || vif.irq_vector != 8'h09)
            `uvm_error("PIC_IRQ", "IRQ1 vector or interrupt missing")
        vif.irq_ack = 1'b1;
        @(negedge vif.clk);
        vif.irq_ack = 1'b0;
        if (vif.irq_out)
            `uvm_error("PIC_IRQ", "IRQ1 did not clear after acknowledgement")
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h20;
        wseq.start(env.agt.sqr);
        // Exercise cascaded initialization and non-specific EOI encodings.
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h11;
        wseq.start(env.agt.sqr);
        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h20;
        wseq.start(env.agt.sqr);
        wseq.wdata = 8'h04;
        wseq.start(env.agt.sqr);
        wseq.wdata = 8'h01;
        wseq.start(env.agt.sqr);
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'h20;
        wseq.start(env.agt.sqr);
        repeat (2) @(negedge vif.clk);
        `uvm_info("SMOKE", "PIC smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
