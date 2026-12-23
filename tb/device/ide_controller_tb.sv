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
//  File        : ide_controller_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ide_controller_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for ide_controller that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify IDE controller sector reads and LBA addressing
//    - Verify out-of-range, zero-count, and recovery after a rejected command
//  Test Flow:
//    1. Configure LBA and sector count and issue read commands via wr/rd
//    2. Check the first word and that the high LBA nibble is not aliased
//    3. Verify out-of-range errors, zero count treated as 256 sectors, and recovery after rejection
//  Key Checkpoints:
//    - Sector data is correct and LBA addressing has no aliasing
//    - Abnormal commands report errors and recover correctly
// ============================================================================

// ============================================================================

`timescale 1ns/1ps

module ide_controller_tb;

    logic        clk;
    logic        rst_n;
    logic        io_valid;
    logic        io_we;
    logic [15: 0] io_addr;
    logic [15: 0] io_wdata;
    logic [15: 0] io_rdata;

    logic ide_hit;
    logic cs_n;
    logic wr_n;
    logic rd_n;
    assign ide_hit = ((io_addr >= 16'h01F0) && (io_addr <= 16'h01F7)) || (io_addr == 16'h03F6);
    assign cs_n    = !(io_valid && ide_hit);
    assign wr_n    = !(io_valid && io_we && ide_hit);
    assign rd_n    = !(io_valid && !io_we && ide_hit);

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    ide_controller #(
        .P_SECTOR_BYTES  (512),
        .P_SECTOR_COUNT  (4),
        .P_USE_SDIO_DISK (1'b0)
    ) dut (
        .i_cs_n         (cs_n),
        .i_rd_n         (rd_n),
        .i_wr_n         (wr_n),
        .i_addr         (io_addr),
        .i_wdata        (io_wdata),
        .o_rdata        (io_rdata),
        .o_sdio_clk     (),
        .o_sdio_cmd_out (),
        .o_sdio_cmd_oe  (),
        .i_sdio_cmd_in  (1'b1),
        .o_sdio_dat_out (),
        .o_sdio_dat_oe  (),
        .i_sdio_dat_in  (4'hF),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Drive a 16-bit IDE I/O write cycle.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    //   - Drive io_wdata from {8'h0, d}.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we    = 1'b1;
        io_addr  = a;
        io_wdata = {8'h0, d};
        @(negedge clk);
        io_valid = 1'b0;
    endtask

    // Drive a 16-bit IDE I/O read cycle and capture the returned word.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    task automatic rd(input logic [15: 0] a, output logic [15: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we    = 1'b0;
        io_addr  = a;
        @(negedge clk);
        d        = io_rdata;
        io_valid = 1'b0;
    endtask

    logic [15: 0] rb;

    // Program a disk read and verify data returned from the IDE model.
    // Verification objectives:
    //   - Verify IDE controller sector reads and LBA addressing
    //   - Verify out-of-range, zero-count, and recovery after a rejected command
    // Key checkpoints:
    //   - Sector data is correct and LBA addressing has no aliasing
    //   - Abnormal commands report errors and recover correctly
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, io_valid, io_we to their programmed values.
    //   - Drive io_addr from 16'h0.
    //   - Drive io_wdata from 16'h0.
    //   - Drive dut.u_disk.g_bram_only.image[512] from 8'hA5.
    //   - Drive dut.u_disk.g_bram_only.image[513] from 8'h5A.
    //   - Wait for 3 negedge clk events before proceeding.
    //   - Invoke wr to drive a 16-bit IDE I/O write cycle.
    //   - Invoke rd to drive a 16-bit IDE I/O read cycle and capture the returned word.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL IDE sector 1 first word %h).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL IDE command aliased the high LBA nibble, status %h).
    initial begin
        clk                               = 1'b0;
        rst_n                             = 1'b0;
        io_valid                          = 1'b0;
        io_we                             = 1'b0;
        io_addr                           = 16'h0;
        io_wdata                          = 16'h0;
        dut.u_disk.g_bram_only.image[512] = 8'hA5;
        dut.u_disk.g_bram_only.image[513] = 8'h5A;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        wr(16'h01F2, 8'h01);
        wr(16'h01F3, 8'h01);
        wr(16'h01F4, 8'h00);
        wr(16'h01F5, 8'h00);
        wr(16'h01F6, 8'hE0);
        wr(16'h01F7, 8'h20);
        rd(16'h01F0, rb);
        if (rb !== 16'h5AA5)
            $fatal(1, "FAIL IDE sector 1 first word %h", rb);

        wr(16'h01F6, 8'hE1);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h41)
            $fatal(1, "FAIL IDE command aliased the high LBA nibble, status %h", rb[ 7: 0]);
        rd(16'h01F1, rb);
        if (rb[ 7: 0] !== 8'h10)
            $fatal(1, "FAIL IDE out-of-range error %h", rb[ 7: 0]);

        wr(16'h01F6, 8'hE0);
        wr(16'h01F2, 8'h00);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h41)
            $fatal(1, "FAIL IDE zero count should request 256 sectors, status %h", rb[ 7: 0]);

        wr(16'h01F2, 8'h01);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h48)
            $fatal(1, "FAIL IDE did not recover after a rejected command, status %h", rb[ 7: 0]);

        $display("PASS ide_controller_tb");
        $finish;
    end

endmodule
