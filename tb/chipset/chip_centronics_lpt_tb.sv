// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : chip_centronics_lpt_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_centronics_lpt_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_centronics_lpt that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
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
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    task automatic wr(input logic [15: 0] a, input  logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1;
        io_we    = 1;
        io_addr  = a;
        io_wdata = d;
        @(negedge clk);
        io_valid = 0;
    endtask

    // Functional block: Drive a single LPT I/O read cycle and capture the returned byte.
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
    // Functional block: Main stimulus: reset, program the data register, and verify readback and idle status.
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
        $display("PASS chip_centronics_lpt_tb");
        $finish;
    end

endmodule
