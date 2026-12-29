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
//  File       : chip_8259_pic_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_8259_pic that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_8259_pic_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify initialization and interrupt request response of the 8259 PIC
//    - Verify interrupt output and masking/priority behavior
//  Test Flow:
//    1. Write initialization and operation command words via the wr task
//    2. Assert interrupt requests and observe the interrupt output
//    3. Check the pic intr signal against expectations
//  Key Checkpoints:
//    - Interrupt requests are acknowledged correctly
//    - The interrupt output signal is asserted
// ============================================================================

// ============================================================================
// chip_8259_pic testbench -- single master initialization + IMR + interrupt lines (ISA parallel port)
// ============================================================================
module chip_8259_pic_tb;

    logic         clk;
    logic         rst_n;
    logic         valid;
    logic         we;
    logic [15: 0] addr;
    logic [ 7: 0] wdata;
    logic [ 7: 0] rdata;
    logic [ 7: 0] ir;
    logic         intr, inta;
    logic [ 7: 0] vector;
    logic         hit;
    logic         cs_n;
    logic         wr_n;
    logic         rd_n;

    assign hit  = (addr >= 16'h0020) && (addr <= 16'h0021);
    assign cs_n = !(valid && hit);
    assign wr_n = !(valid && we && hit);
    assign rd_n = !(valid && !we && hit);

    chip_8259_pic dut (
        .i_cs_n        ( cs_n ),
        .i_rd_n        ( rd_n ),
        .i_wr_n        ( wr_n ),
        .i_a0          ( addr[0] ),
        .i_d           ( wdata ),
        .o_d           ( rdata ),
        .i_elcr        ( 8'h00 ),
        .i_ir          ( ir ),
        .i_inta        (inta),
        .o_intr        ( intr ),
        .o_inta_vector (vector),
        .clk           ( clk ),
        .rst_n         ( rst_n )
    );

    // Free-running clock generator with a 5 time half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // Drive a single I/O write cycle to the PIC.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr, wdata to their programmed values.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(negedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(negedge clk);
        valid = 0;
    endtask

    task automatic rd(input logic [15: 0] a, input logic [7: 0] expected);
        @(negedge clk);
        valid = 1'b1;
        we = 1'b0;
        addr = a;
        #1;
        if (rdata !== expected)
            $fatal(1, "PIC read %h got %h expected %h", a, rdata, expected);
        @(negedge clk);
        valid = 1'b0;
    endtask
    task automatic acknowledge();
        @(negedge clk);
        inta = 1'b1;
        @(negedge clk);
        inta = 1'b0;
    endtask

    // Main stimulus: initialize the PIC, inject IR lines, and verify vector and mask behavior.
    // Verification objectives:
    //   - Verify initialization and interrupt request response of the 8259 PIC
    //   - Verify interrupt output and masking/priority behavior
    // Key checkpoints:
    //   - Interrupt requests are acknowledged correctly
    //   - The interrupt output signal is asserted
    // Test sequence:
    //   - Drive ir from 8'h0.
    //   - Drive the stimulus/control signals rst_n, valid, we to their programmed values.
    //   - Drive addr from 16'h0020.
    //   - Drive wdata from '0.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke wr to drive a single I/O write cycle to the PIC.
    //   - Advance to the next falling edge of the clock.
    //   - Drive ir from 8'h01.
    //   - Advance simulation time by 1 time units.
    initial begin : main_test
        clk   = 1'b0;
        ir    = 8'h0;
        inta  = 1'b0;
        rst_n = 1'b0;
        valid = 0;
        we    = 0;
        addr  = 16'h0020;
        wdata = '0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        wr(16'h0020, 8'h13);
        wr(16'h0021, 8'h08);
        wr(16'h0021, 8'h01);
        wr(16'h0021, 8'hBF);
        @(negedge clk);
        ir = 8'h40;
        @(negedge clk);
        ir = 8'h00;
        repeat (4) @(negedge clk);
        if (!intr || vector != 8'h0E)
            $fatal(1, "PIC did not hold IRQ6 pending until INTA");
        inta = 1'b1;
        @(negedge clk);
        inta = 1'b0;
        if (intr)
            $fatal(1, "PIC did not accept IRQ6");
        ir = 8'h40;
        @(negedge clk);
        ir = 8'h00;
        if (intr)
            $fatal(1, "PIC accepted the same IRQ before EOI");
        wr(16'h0020, 8'h20);
        @(negedge clk);
        if (!intr || vector != 8'h0E)
            $fatal(1, "PIC did not release pending IRQ6 after EOI");
        inta = 1'b1;
        @(negedge clk);
        inta = 1'b0;
        wr(16'h0020, 8'h0B);
        wr(16'h0020, 8'h66);
        wr(16'h0020, 8'h13);
        wr(16'h0021, 8'h2F);
        wr(16'h0021, 8'h03);
        wr(16'h0021, 8'h00);
        ir = 8'h04;
        @(negedge clk);
        ir = 8'h00;
        repeat (2) @(negedge clk);
        if (!intr || vector != 8'h2A)
            $fatal(1, "PIC vector base alignment failed");
        // Simultaneous requests, in-service priority, masking and specific EOI.
        wr(16'h0020, 8'h13);
        wr(16'h0021, 8'h20);
        wr(16'h0021, 8'h01);
        wr(16'h0021, 8'hF5);
        @(negedge clk);
        ir = 8'h0A;
        @(negedge clk);
        ir = 8'h00;
        if (!intr || vector != 8'h21)
            $fatal(1, "PIC priority selection failed");
        acknowledge();
        wr(16'h0020, 8'h0B);
        rd(16'h0020, 8'h02);
        if (intr)
            $fatal(1, "PIC allowed lower priority during service");
        wr(16'h0021, 8'hFD);
        wr(16'h0020, 8'h61);
        if (intr)
            $fatal(1, "PIC ignored mask");
        wr(16'h0021, 8'hF5);
        if (!intr || vector != 8'h23)
            $fatal(1, "PIC did not retain masked request");
        acknowledge();
        wr(16'h0020, 8'h63);
        rd(16'h0020, 8'h00);
        // Level mode with automatic EOI reasserts while the input remains high.
        wr(16'h0020, 8'h1B);
        wr(16'h0021, 8'h30);
        wr(16'h0021, 8'h03);
        wr(16'h0021, 8'hFE);
        @(negedge clk);
        ir = 8'h01;
        repeat (2) @(negedge clk);
        if (!intr || vector != 8'h30)
            $fatal(1, "PIC level request missing");
        acknowledge();
        repeat (2) @(negedge clk);
        if (!intr)
            $fatal(1, "PIC automatic EOI did not reassert level");
        ir = 8'h00;
        repeat (2) @(negedge clk);
        if (intr)
            $fatal(1, "PIC level request did not clear");
        // Cross every reachable ISR bitmap, mask and level request.
        begin : exhaustive_priority
            int priority_idx[256];
            for (int bits = 0; bits < 256; bits++) begin
                priority_idx[bits] = 8;
                for (int k = 7; k >= 0; k--)
                    if ((bits & (1 << k)) != 0)
                        priority_idx[bits] = k;
            end
            for (int service = 0; service < 256; service++) begin
                ir = 8'h00;
                wr(16'h0020, 8'h1B);
                wr(16'h0021, 8'h20);
                wr(16'h0021, 8'h01);
                wr(16'h0021, 8'h00);
                for (int k = 7; k >= 0; k--)
                    if ((service & (1 << k)) != 0) begin
                        @(negedge clk);
                        ir = 8'(1 << k);
                        @(negedge clk);
                        if (!intr || vector !== 8'(32 + k))
                            $fatal(1, "PIC could not enter ISR bit %0d", k);
                        inta = 1'b1;
                        @(negedge clk);
                        inta = 1'b0;
                        ir = 8'h00;
                        @(negedge clk);
                    end
                for (int mask = 0; mask < 256; mask++) begin
                    wr(16'h0021, 8'(mask));
                    for (int req = 0; req < 256; req++) begin
                        int winner;
                        winner = priority_idx[req & ~mask & 255];
                        @(negedge clk);
                        ir = 8'(req);
                        @(negedge clk);
                        if (intr !== (winner < priority_idx[service]) ||
                            (winner < priority_idx[service] && vector !== 8'(32 + winner)))
                            $fatal(1, "PIC ISR=%h mask=%h request=%h vector=%h",
                                   8'(service), 8'(mask), 8'(req), vector);
                    end
                end
            end
        end
        @(negedge clk);
        ir = 8'h00;
        $display("PASS chip_8259_pic_tb");
        $finish;
    end

endmodule
