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
//  File       : pit_test_smoke.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Smoke test for chip_8254_pit.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for chip_8254_pit
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_8254_pit to verify the basic read/write datapath
//    - Covers counter mode programming and count value readback
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class pit_smoke_test extends pit_test_base;

    `uvm_component_utils(pit_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: program a PIT channel and verify mode, count load, and readback.
    // Verification objectives:
    //   - Run a smoke test on chip_8254_pit to verify the basic read/write datapath
    //   - Covers counter mode programming and count value readback
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Drive wseq.waddr from 16'h0003.
    //   - Drive wseq.wdata from 8'b00110110.
    //   - Start the wseq sequence on its sequencer to drive bus transactions.
    //   - Drive wseq.wdata from 8'hE8.
    //   - Drive wseq.wdata from 8'h03.
    //   - Drive wseq.wdata from 8'b00000000.
    task run_phase(uvm_phase phase);
        write_byte_seq wseq;
        read_byte_seq  rseq;

        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);

        // T1: control word — counter 0, LSB/MSB, mode 3, binary
        `uvm_info("TEST", "T1: CW ch0 mode3 LSB/MSB", UVM_LOW)
        wseq = write_byte_seq::type_id::create("wseq");
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'b00110110;  // ch0, LSB+MSB, mode3, binary
        wseq.start(env.agt.sqr);

        // T2: write count LOW then HIGH to ch0
        `uvm_info("TEST", "T2: write count 1000 to ch0", UVM_LOW)
        wseq.waddr = 16'h0000;
        wseq.wdata = 8'hE8;  // low byte of 1000
        wseq.start(env.agt.sqr);
        wseq.wdata = 8'h03;  // high byte of 1000
        wseq.start(env.agt.sqr);

        // T3: latch counter 0 and read
        `uvm_info("TEST", "T3: latch+read ch0", UVM_LOW)
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'b00000000;  // latch ch0
        wseq.start(env.agt.sqr);

        rseq = read_byte_seq::type_id::create("rseq");
        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("ch0 latched low  = %02h", rseq.rdata), UVM_LOW)

        rseq.raddr = 16'h0000;
        rseq.start(env.agt.sqr);
        `uvm_info("SMOKE", $sformatf("ch0 latched high = %02h", rseq.rdata), UVM_LOW)

        // T4: counter 1, mode 2, LSB only
        `uvm_info("TEST", "T4: CW ch1 mode2 LSB-only", UVM_LOW)
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'b01010100;  // ch1, LSB, mode2, binary
        wseq.start(env.agt.sqr);

        wseq.waddr = 16'h0001;
        wseq.wdata = 8'h20;  // count = 32
        wseq.start(env.agt.sqr);

        // Program every channel, access format, raw mode and BCD combination.
        wseq.waddr = 16'h0003;
        for (int ch = 0; ch < 3; ch++)
            for (int fmt = 1; fmt <= 3; fmt++)
                for (int mode = 0; mode < 8; mode++)
                    for (int bcd = 0; bcd < 2; bcd++) begin
                        wseq.wdata = 8'((ch << 6) | (fmt << 4) | (mode << 1) | bcd);
                        wseq.start(env.agt.sqr);
                    end
        wseq.waddr = 16'h0003;
        wseq.wdata = 8'hB0;
        wseq.start(env.agt.sqr);
        wseq.waddr = 16'h0002;
        wseq.wdata = 8'h03;
        wseq.start(env.agt.sqr);
        wseq.wdata = 8'h00;
        wseq.start(env.agt.sqr);
        repeat (2) @(negedge vif.clk);
        `uvm_info("SMOKE", "PIT smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
