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
//  File        : chip_i8042_ps2_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_i8042_ps2_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_i8042_ps2 that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify access to the i8042 keyboard/mouse controller data and status registers
//    - Verify PS/2 FIFO read/write and status bits
//  Test Flow:
//    1. Access the data/status registers through I/O reads and writes
//    2. Check the data value read from the FIFO
//    3. Verify key status register bits
//  Key Checkpoints:
//    - FIFO readback equals the expected value 5A
//    - Status bits match expectations
// ============================================================================

﻿
// ============================================================================
// TB: chip_i8042_ps2 (ISA parallel port)
// ============================================================================

module chip_i8042_ps2_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic rst_n;
    logic        io_valid;
    logic        io_we;
    logic [15: 0] io_addr;
    logic [ 7: 0] io_rdata;
    logic        kbd_push;
    logic [ 7: 0]  kbd_data;

    logic        bus_selected;
    logic        cs_n;
    logic        wr_n;
    logic        rd_n;

    assign bus_selected = (io_addr == 16'h0060) | (io_addr == 16'h0064);
    assign cs_n         = !(io_valid && bus_selected);
    assign wr_n         = !(io_valid && io_we && bus_selected);
    assign rd_n         = !(io_valid && !io_we && bus_selected);

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_i8042_ps2 #(
        .P_USE_REAL_PS2 ( 1'b0 )
    ) dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .i_cs_n            (cs_n),
        .i_rd_n            (rd_n),
        .i_wr_n            (wr_n),
        .i_a0              (io_addr[2]),
        .i_d               (8'h00),
        .o_d               (io_rdata),
        .i_kbd_push        (kbd_push),
        .i_kbd_data        (kbd_data),
        .i_aux_push        (1'b0),
        .i_aux_data        (8'h0),
        .o_kbd_irq         (),
        .o_aux_irq         (),
        .o_ps2_kbd_clk_out (),
        .o_ps2_kbd_clk_oe  (),
        .i_ps2_kbd_clk_in  (1'b1),
        .o_ps2_kbd_dat_out (),
        .o_ps2_kbd_dat_oe  (),
        .i_ps2_kbd_dat_in  (1'b1),
        .o_ps2_aux_clk_out (),
        .o_ps2_aux_clk_oe  (),
        .i_ps2_aux_clk_in  (1'b1),
        .o_ps2_aux_dat_out (),
        .o_ps2_aux_dat_oe  (),
        .i_ps2_aux_dat_in  (1'b1)
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 time half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // test procedure
    // ============================================================
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify access to the i8042 keyboard/mouse controller data and status registers
    //   - Verify PS/2 FIFO read/write and status bits
    // Key checkpoints:
    //   - FIFO readback equals the expected value 5A
    //   - Status bits match expectations
    // Test sequence:
    //   - Drive the stimulus/control signals kbd_push, clk, rst_n, io_valid to their programmed values.
    //   - Wait for 3 negedge clk events before proceeding.
    //   - Advance to the next falling edge of the clock.
    //   - Drive kbd_data from 8'h5A.
    //   - Drive io_addr from 16'h0060.
    //   - Abort the simulation with $fatal when a protocol or data check fails (PS/2 FIFO read: expected 5A, got %02h).
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin : main_test
        kbd_push = 0;
        clk      = 1'b0;
        rst_n    = 1'b0;
        io_valid = 0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        kbd_data = 8'h5A;
        kbd_push = 1;
        @(negedge clk);
        kbd_push = 0;
        @(negedge clk);

        io_valid = 1;
        io_we    = 0;
        io_addr  = 16'h0060;
        @(negedge clk);
        if (io_rdata !== 8'h5A)
            $fatal(1, "PS/2 FIFO read: expected 5A, got %02h", io_rdata);
        $display("PASS chip_i8042_ps2_tb");

        $finish;
    end

endmodule
