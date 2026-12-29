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
//  File       : chip_centronics_lpt_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_centronics_lpt that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_centronics_lpt_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify read/write of the Centronics parallel port data and status registers
//    - Verify data readback and idle status encoding
//  Test Flow:
//    1. Write the data register via wr and read it back
//    2. Read the status register and check the idle status value
//    3. Compare readback values against expectations
//  Key Checkpoints:
//    - Data readback equals the written value A5
//    - Idle status readback equals 7B
// ============================================================================

// ============================================================================
// chip_centronics_lpt testbench -- write data port, read status/control (ISA parallel port)
// ============================================================================
`timescale 1ns/1ps

module chip_centronics_lpt_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic rst_n;
    logic        io_valid, io_we;
    logic [15: 0] io_addr;
    logic [ 7: 0] io_wdata, io_rdata;

    logic        bus_selected;
    logic        cs_n;
    logic        wr_n;
    logic        rd_n;

    assign bus_selected = (io_addr >= 16'h0378) && (io_addr <= 16'h037F);
    assign cs_n         = !(io_valid && bus_selected);
    assign wr_n         = !(io_valid && io_we && bus_selected);
    assign rd_n         = !(io_valid && !io_we && bus_selected);

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_centronics_lpt dut (
        .clk    (clk),
        .rst_n  (rst_n),
        .i_cs_n (cs_n),
        .i_rd_n (rd_n),
        .i_wr_n (wr_n),
        .i_a    (io_addr[ 2: 0]),
        .i_d    (io_wdata),
        .o_d    (io_rdata)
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
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr, io_wdata to their programmed values.
    task automatic wr(input logic [15: 0] a, input  logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1;
        io_we    = 1;
        io_addr  = a;
        io_wdata = d;
        @(negedge clk);
        io_valid = 0;
    endtask

    // Drive a single LPT I/O read cycle and capture the returned byte.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1;
        io_we    = 0;
        io_addr  = a;
        @(negedge clk);
        d        = io_rdata;
        io_valid = 0;
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    logic [ 7: 0] rb;

    // Main stimulus: reset, program the data register, and verify readback and idle status.
    // Verification objectives:
    //   - Verify read/write of the Centronics parallel port data and status registers
    //   - Verify data readback and idle status encoding
    // Key checkpoints:
    //   - Data readback equals the written value A5
    //   - Idle status readback equals 7B
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, io_valid to their programmed values.
    //   - Wait for 4 negedge clk events before proceeding.
    //   - Wait for 2 negedge clk events before proceeding.
    //   - Invoke wr to drive a write transfer on the bus/interface.
    //   - Invoke rd to drive a single LPT I/O read cycle and capture the returned byte.
    //   - Abort the simulation with $fatal when a protocol or data check fails (LPT data readback: expected A5, got %02h).
    //   - Abort the simulation with $fatal when a protocol or data check fails (LPT idle status: expected 7B, got %02h).
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin : main_test
        clk      = 1'b0;
        rst_n    = 1'b0;
        io_valid = 1'b0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);

        wr(16'h0378, 8'hA5);
        rd(16'h0378, rb);
        if (rb !== 8'hA5)
            $fatal(1, "LPT data readback: expected A5, got %02h", rb);
        rd(16'h0379, rb);
        if (rb !== 8'h7B)
            $fatal(1, "LPT idle status: expected 7B, got %02h", rb);
        wr(16'h037A, 8'h35);
        rd(16'h037A, rb);
        if (rb !== 8'h35)
            $fatal(1, "LPT control readback: %h", rb);
        wr(16'h037B, 8'hFF);
        rd(16'h0378, rb);
        if (rb !== 8'hA5)
            $fatal(1, "Unimplemented LPT register changed data: %h", rb);
        rd(16'h037B, rb);
        if (rb !== 8'hFF)
            $fatal(1, "Unimplemented LPT register read: %h", rb);
        // Cross all data and control register values.
        for (int data = 0; data < 256; data++) begin
            wr(16'h0378, 8'(data));
            for (int control = 0; control < 256; control++) begin
                wr(16'h037A, 8'(control));
                rd(16'h0378, rb);
                if (rb !== 8'(data))
                    $fatal(1, "LPT data=%h control=%h read=%h", 8'(data), 8'(control), rb);
                rd(16'h037A, rb);
                if (rb !== 8'(control))
                    $fatal(1, "LPT control=%h read=%h", 8'(control), rb);
            end
        end
        $display("PASS chip_centronics_lpt_tb");
        $finish;
    end

endmodule
