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
//  File        : chip_8259_pic_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_8259_pic_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_8259_pic that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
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
        .i_cs_n         ( cs_n ),
        .i_rd_n         ( rd_n ),
        .i_wr_n         ( wr_n ),
        .i_a0           ( addr[0] ),
        .i_d            ( wdata ),
        .o_d            ( rdata ),
        .i_ir           ( ir ),
        .i_inta         (inta),
        .o_intr         ( intr ),
        .o_inta_vector  (vector),
        .clk            ( clk ),
        .rst_n          ( rst_n )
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
        @(posedge clk);
        valid = 1;
        we    = 1;
        addr  = a;
        wdata = d;
        @(posedge clk);
        valid = 0;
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
        $display("PASS chip_8259_pic_tb");
        $finish;
    end

endmodule
