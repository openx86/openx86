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
//  File       : chip_8254_pit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_8254_pit that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_8254_pit_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify mode programming and waveform output of the three counter channels of the 8254 PIT
//    - Verify count loading and OUT phase lengths
//  Test Flow:
//    1. Program control words and count values via wr/rd
//    2. Configure channel 0 with program_ch0 and capture the first low level with wait_first_low
//    3. Measure phase lengths with measure_phase_lengths and compare to theoretical values
//  Key Checkpoints:
//    - OUT waveform phase lengths match the programmed counts
//    - Register readback and counter behavior are consistent
// ============================================================================

// ============================================================================
// chip_8254_pit testbench
// ============================================================================
`timescale 1ns/1ps
module chip_8254_pit_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic        valid;
    logic        we;
    logic [15: 0] addr;
    logic [ 7: 0] wdata;
    logic [ 7: 0] rdata;
    logic        out0, out1, out2;

    logic hit;
    logic cs_n;
    logic wr_n;
    logic rd_n;

    assign hit = (addr >= 16'h0040) && (addr <= 16'h0043);
    assign cs_n = !(valid && hit);
    assign wr_n = !(valid && we && hit);
    assign rd_n = !(valid && !we && hit);

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;
    int high_len;
    int low_len;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_8254_pit dut (
        .clk    ( clk ),
        .rst_n  ( rst_n ),
        .i_cs_n ( cs_n ),
        .i_rd_n ( rd_n ),
        .i_wr_n ( wr_n ),
        .i_a    ( addr[ 1: 0] ),
        .i_d    ( wdata ),
        .o_d    ( rdata ),
        .o_out0 ( out0 ),
        .o_out1 ( out1 ),
        .o_out2 ( out2 )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Verification task wr: drive a write transfer on the bus/interface.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr, wdata to their programmed values.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(posedge clk);
        valid = 0;
    endtask

    // Drive a single I/O read cycle and capture the returned data byte.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr to their programmed values.
    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(posedge clk);
        valid = 1;
        we    = 0;
        addr  = a;
        @(posedge clk);
        d     = rdata;
        valid = 0;
    endtask

    // Record a pass or fail for a boolean condition with a labeled message.
    // Operation:
    //   - Check !cond; raise a failure if the condition is violated.
    //   - Report a diagnostic error/warning for a failed expectation (FAIL: %s).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check(input logic cond, input string msg);
        if (!cond) begin
            fail_cnt++;
            $error("FAIL: %s", msg);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // Program a counter with the control word and the bytes required by the RW format.
    // Operation:
    //   - Invoke wr to drive a write transfer on the bus/interface.
    //   - Decode ctrl[ 5: 4] to select the corresponding register/operation path.
    task automatic program_ch0(input logic [ 7: 0] ctrl, input logic [15: 0] init_count);
        wr(16'h0043, ctrl);
        unique case (ctrl[ 5: 4])
            2'b01: begin
                wr(16'h0040, init_count[ 7: 0]);
            end
            2'b10: begin
                wr(16'h0040, init_count[15: 8]);
            end
            2'b11: begin
                wr(16'h0040, init_count[ 7: 0]);
                wr(16'h0040, init_count[15: 8]);
            end
            default: ;
        endcase
    endtask

    // Measure the durations of the current OUT high and low phases in clock cycles.
    // Operation:
    //   - Drive o_high_len from 0.
    //   - Drive o_low_len from 0.
    //   - Loop while (out0 === 1'b1) && (o_high_len < 64) holds, stepping through the operation until completion.
    task automatic measure_phase_lengths(output int o_high_len, output int o_low_len);
        o_high_len = 0;
        o_low_len  = 0;

        // While block: Repeat the loop body while (out0 === 1'b1) && (o_high_len < 64) holds, advancing state each iteration until it fails.
        while ((out0 === 1'b1) && (o_high_len < 64)) begin
            @(posedge clk);
            o_high_len++;
        end

        // While block: Repeat the loop body while (out0 === 1'b0) && (o_low_len < 64) holds, advancing state each iteration until it fails.
        while ((out0 === 1'b0) && (o_low_len < 64)) begin
            @(posedge clk);
            o_low_len++;
        end
    endtask

    // Wait up to a cycle bound for the first OUT low transition after programming.
    // Operation:
    //   - Iterate over n = 0; n < max_cycles; n = n + 1 to apply/check each directed vector or index.
    task automatic wait_first_low(input int max_cycles, output logic seen_low);
        int n;
        seen_low = 1'b0;
        for (n = 0; n < max_cycles; n = n + 1) begin
            if (out0 === 1'b0) begin
                seen_low = 1'b1;
                break;
            end
            @(posedge clk);
        end
    endtask

    logic seen_low;

    task automatic stable_write(input logic [1: 0] port_num, input logic [7: 0] data);
        @(negedge clk);
        valid = 1'b1;
        we = 1'b1;
        addr = 16'h0040 + 16'(port_num);
        wdata = data;
        @(negedge clk);
        valid = 1'b0;
    endtask
    task automatic stable_read(input logic [1: 0] port_num, input logic [7: 0] expected);
        @(negedge clk);
        valid = 1'b1;
        we = 1'b0;
        addr = 16'h0040 + 16'(port_num);
        #1;
        if (rdata !== expected)
            $fatal(1, "PIT port %0d got %h expected %h", port_num, rdata, expected);
        @(negedge clk);
        valid = 1'b0;
    endtask
    // Main stimulus: check modes 0, 2, 3, 4, and 5 waveform and count behavior.
    // Verification objectives:
    //   - Verify mode programming and waveform output of the three counter channels of the 8254 PIT
    //   - Verify count loading and OUT phase lengths
    // Key checkpoints:
    //   - OUT waveform phase lengths match the programmed counts
    //   - Register readback and counter behavior are consistent
    // Test sequence:
    //   - Drive the stimulus/control signals rst_n, valid, we to their programmed values.
    //   - Drive addr from '0.
    //   - Drive wdata from '0.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke check to record a pass or fail for a boolean condition with a labeled message.
    //   - Advance to the next rising edge of the clock.
    //   - Invoke wait_first_low to wait up to a cycle bound for the first OUT low transition after programming.
    //   - Evaluate seen_low and drive the corresponding conditional behavior.
    //   - Invoke measure_phase_lengths to measure the durations of the current OUT high and low phases in clock cycles.
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        valid = 0;
        we    = 0;
        addr  = '0;
        wdata = '0;
        fail_cnt = 0;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        // Mode 0, RW=LSB/MSB, count=3:
        // OUT low after programming, high at terminal count (N+1 clocks from write).
        program_ch0(8'h30, 16'd3);
        check(out0 === 1'b0, "mode0: OUT low immediately after programming");
        repeat (3) @(posedge clk);
        check(out0 === 1'b0, "mode0: OUT still low before terminal count");
        @(posedge clk);
        check(out0 === 1'b1, "mode0: OUT high on terminal count");

        // Mode 2, RW=LSB/MSB, count=4:
        // OUT high by default, generates one-clock low pulses.
        program_ch0(8'h34, 16'd4);
        check(out0 === 1'b1, "mode2: OUT high after programming");
        wait_first_low(64, seen_low);
        check(seen_low, "mode2: low pulse observed");
        if (seen_low) begin
            check(out0 === 1'b0, "mode2: low pulse asserted");
            @(posedge clk);
            check(out0 === 1'b1, "mode2: low pulse width is one clock");
        end

        // Mode 3 odd count=5:
        // High phase=(N+1)/2=3, low phase=(N-1)/2=2.
        program_ch0(8'h36, 16'd5);
        @(posedge clk);
        measure_phase_lengths(high_len, low_len);
        check(high_len == 3, "mode3 odd: high width should be 3 clocks");
        check(low_len == 2, "mode3 odd: low width should be 2 clocks");

        // Mode alias check: M2:M1:M0=111 should alias Mode 3.
        program_ch0(8'h3E, 16'd4);
        @(posedge clk);
        measure_phase_lengths(high_len, low_len);
        check(high_len == 2, "mode alias 111: high width should be 2 clocks");
        check(low_len == 2, "mode alias 111: low width should be 2 clocks");

        // RW format check: LSB-only should load count with MSB=0.
        program_ch0(8'h10, 16'd3);
        check(out0 === 1'b0, "rw lsb-only: mode0 OUT low after write");
        repeat (3) @(posedge clk);
        check(out0 === 1'b0, "rw lsb-only: still low before terminal count");
        @(posedge clk);
        check(out0 === 1'b1, "rw lsb-only: OUT high on terminal count");

        // Programming channel 1 must not pause channel 0.
        program_ch0(8'h30, 16'd100);
        repeat (3) @(negedge clk);
        valid = 1'b1;
        we = 1'b1;
        addr = 16'h0043;
        wdata = 8'h50;
        repeat (4) @(negedge clk);
        valid = 1'b0;
        check(dut.count[0] < 17'd100, "channel 0 runs during channel 1 programming");
        // Read-back status takes precedence over the latched count.
        stable_write(2'd3, 8'h30);
        stable_write(2'd3, 8'hE2);
        stable_read(2'd0, 8'h70);
        stable_write(2'd0, 8'h34);
        stable_write(2'd0, 8'h12);
        stable_write(2'd3, 8'hC2);
        stable_read(2'd0, 8'h30);
        stable_read(2'd0, dut.latch_count[0][7:0]);
        stable_read(2'd0, dut.latch_count[0][15:8]);
        stable_write(2'd3, 8'hE2);
        stable_read(2'd0, 8'h30);
        // Cross channel, access format, raw mode and BCD in status read-back.
        for (int ch = 0; ch < 3; ch++)
            for (int rw = 1; rw <= 3; rw++)
                for (int mode = 0; mode < 8; mode++)
                    for (int bcd = 0; bcd < 2; bcd++) begin
                        logic [7:0] control, status;
                        control = 8'((ch << 6) | (rw << 4) | (mode << 1) | bcd);
                        status = 8'h40 | 8'(rw << 4) | 8'(mode << 1) | 8'(bcd) |
                                 (mode == 0 ? 8'h00 : 8'h80);
                        stable_write(2'd3, control);
                        stable_write(2'd3, 8'hE0 | 8'(2 << ch));
                        stable_read(2'(ch), status);
                    end
        if (fail_cnt == 0) begin
            $display("PASS chip_8254_pit_tb");
            $finish;
        end else begin
            $fatal(1, "i8254_pit_tb FAIL: %0d checks failed", fail_cnt);
        end
    end

endmodule
