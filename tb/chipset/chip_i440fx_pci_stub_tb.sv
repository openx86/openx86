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
//  File        : chip_i440fx_pci_stub_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : chip_i440fx_pci_stub_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for chip_i440fx_pci_stub that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify read/write behavior of i440fx PCI stub configuration space registers
//    - Verify vendor/device ID and command/status configuration fields
//  Test Flow:
//    1. Read and write configuration space items via wr_cfg/rd_cfg
//    2. Compare readback values using check/check_eq
//    3. Count failures and report a conclusion
//  Key Checkpoints:
//    - Configuration register readback values match expectations
//    - Failure count is zero
// ============================================================================

// ============================================================================
// chip_i440fx_pci_stub testbench: CF8 address register, CFC data window (VID/DID,
// class code, Subsys ID, PAM0-6 readback), host-bridge device filtering, and unmapped behavior
// ============================================================================
`timescale 1ns/1ps
module chip_i440fx_pci_stub_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic        cs_n;
    logic        rd_n;
    logic        wr_n;
    logic        addr_n;   // 0=CF8, 1=CFC
    logic [31: 0] wdata;
    logic [31: 0] rdata;

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_i440fx_pci_stub dut (
        .clk      ( clk ),
        .rst_n    ( rst_n ),
        .i_cs_n   ( cs_n ),
        .i_rd_n   ( rd_n ),
        .i_wr_n   ( wr_n ),
        .i_addr_n ( addr_n ),
        .i_d      ( wdata ),
        .o_d      ( rdata )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Toggle the initialized clock every 5 ns to provide the 10 ns period
    // used by configuration transactions and DUT register updates.
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Select CF8 or CFC, hold the write strobes for one clock interval, and
    // release them before allowing the next configuration transaction.
    // Verification task wr_cfg: perform a verification helper operation.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals cs_n, wr_n, addr_n, wdata to their programmed values.
    task automatic wr_cfg(input logic sel_addr, input logic [31: 0] d);
        @(negedge clk);
        cs_n   = 0;
        wr_n   = 0;
        addr_n = sel_addr;
        wdata  = d;
        @(negedge clk);
        cs_n   = 1;
        wr_n   = 1;
        @(posedge clk);
    endtask

    // Drive a PCI configuration read cycle and capture the returned dword.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    //   - Drive the stimulus/control signals cs_n, rd_n, addr_n to their programmed values.
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals d, cs_n, rd_n to their programmed values.
    task automatic rd_cfg(input logic sel_addr, output logic [31: 0] d);
        @(negedge clk);
        cs_n   = 0;
        rd_n   = 0;
        addr_n = sel_addr;
        @(posedge clk);
        #1;
        d = rdata;
        @(negedge clk);
        cs_n = 1;
        rd_n = 1;
        @(posedge clk);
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

    // Compare a 32-bit configuration read against an expected value and report the result.
    // Operation:
    //   - Check got !== exp; raise a failure if the condition is violated.
    //   - Report a diagnostic error/warning for a failed expectation (FAIL: %s got=%h exp=%h).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check_eq(input logic [31: 0] got, input logic [31: 0] exp, input string msg);
        if (got !== exp) begin
            fail_cnt++;
            $error("FAIL: %s got=%h exp=%h", msg, got, exp);
        end else begin
            $display("PASS: %s", msg);
        end
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    // Reset the configuration interface, then verify CF8 selection and CFC
    // reads of identification, class, and PAM registers. Check writable PAM
    // fields, unmapped offsets, and filtering of non-host-bridge devices.
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify read/write behavior of i440fx PCI stub configuration space registers
    //   - Verify vendor/device ID and command/status configuration fields
    // Key checkpoints:
    //   - Configuration register readback values match expectations
    //   - Failure count is zero
    // Test sequence:
    //   - Drive the stimulus/control signals rst_n, cs_n, rd_n, wr_n, addr_n to their programmed values.
    //   - Drive wdata from 32'h0.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke check_eq to compare a 32-bit configuration read against an expected value and report the result.
    //   - Invoke rd_cfg to drive a PCI configuration read cycle and capture the returned dword.
    //   - Invoke wr_cfg to perform a verification helper operation.
    //   - Abort the simulation with $fatal when a protocol or data check fails (chip_i440fx_pci_stub_tb FAIL: %0d checks failed).
    //   - Emit a diagnostic/progress message (chip_i440fx_pci_stub_tb PASS).
    //   - Terminate the simulation with $finish.
    initial begin : main_test
        logic [31: 0] v;
        clk = 1'b0;
        rst_n = 0;
        cs_n  = 1;
        rd_n  = 1;
        wr_n  = 1;
        addr_n = 0;
        wdata = 32'h0;
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // reset default cfg_addr = 0: CFC read with host_sel=0 -> 0xFFFFFFFF
        rd_cfg(1, v);
        check_eq(v, 32'hFFFF_FFFF, "reset: CFC read with addr[31]=0 returns 0xFFFFFFFF");

        // CF8 address register write/readback
        wr_cfg(0, 32'h8000_0000);
        rd_cfg(0, v);
        check_eq(v, 32'h8000_0000, "CF8 address register readback");

        // host bridge VID/DID
        rd_cfg(1, v);
        check_eq(v, 32'h1237_8086, "VID/DID = 8086:1237 (i440FX)");

        // class code (host bridge 0600h)
        wr_cfg(0, 32'h8000_0008);
        rd_cfg(1, v);
        check_eq(v, 32'h0600_0000, "class code 060000 host bridge");

        // Header type (byte 2 = 00h)
        wr_cfg(0, 32'h8000_000C);
        rd_cfg(1, v);
        check_eq(v, 32'h0000_0000, "header type 00h");

        // Subsystem ID (QEMU i440FX: 1AF4:1100)
        wr_cfg(0, 32'h8000_002C);
        rd_cfg(1, v);
        check_eq(v, 32'h1100_1AF4, "subsystem VID/DID = 1AF4:1100");

        // PAM0-2 reset defaults (PAM0=0x10, PAM1/2=0x11)
        wr_cfg(0, 32'h8000_0058);
        rd_cfg(1, v);
        check_eq(v, 32'h1111_1000, "PAM0-2 reset defaults");

        // PAM3-6 reset defaults (all 0x11)
        wr_cfg(0, 32'h8000_005C);
        rd_cfg(1, v);
        check_eq(v, 32'h1111_1111, "PAM3-6 reset defaults");

        // PAM write/readback (0x58: byte1=PAM0, byte2=PAM1, byte3=PAM2)
        wr_cfg(0, 32'h8000_0058);
        wr_cfg(1, 32'h3322_1100);
        rd_cfg(1, v);
        check_eq(v, 32'h3322_1100, "PAM0-2 write/readback");

        // 0x5C: byte0=PAM3 .. byte3=PAM6
        wr_cfg(0, 32'h8000_005C);
        wr_cfg(1, 32'h0403_0201);
        rd_cfg(1, v);
        check_eq(v, 32'h0403_0201, "PAM3-6 write/readback");

        // Unmapped offset read returns 0x0000_0000 (QEMU i440FX behavior)
        wr_cfg(0, 32'h8000_0010);
        rd_cfg(1, v);
        check_eq(v, 32'h0000_0000, "unmapped offset reads 0x00000000");

        // non-host-bridge device (dev1) does not respond
        wr_cfg(0, 32'h8000_0800);
        rd_cfg(1, v);
        check_eq(v, 32'hFFFF_FFFF, "dev1 config space returns 0xFFFFFFFF");

        wr_cfg(0, 32'h0000_0000);
        rd_cfg(1, v);
        check_eq(v, 32'hFFFF_FFFF, "disabled configuration cycle");
        wr_cfg(0, 32'h8001_0000);
        rd_cfg(1, v);
        check_eq(v, 32'hFFFF_FFFF, "nonzero bus does not respond");
        wr_cfg(0, 32'h8000_0100);
        rd_cfg(1, v);
        check_eq(v, 32'hFFFF_FFFF, "nonzero function does not respond");
        // Cross configuration enable, bus, device and function at the vendor ID.
        for (int bus = 0; bus < 256; bus++)
            for (int dev = 0; dev < 32; dev++)
                for (int fn = 0; fn < 8; fn++) begin
                    wr_cfg(0, 32'h8000_0000 | 32'(bus << 16) | 32'(dev << 11) | 32'(fn << 8));
                    rd_cfg(1, v);
                    if (v !== ((bus == 0 && dev == 0 && fn == 0) ? 32'h1237_8086 : 32'hFFFF_FFFF))
                        $fatal(1, "PCI bus=%0d dev=%0d fn=%0d read=%h", bus, dev, fn, v);
                end
        for (int bus = 0; bus < 256; bus++) begin
            wr_cfg(0, 32'(bus << 16));
            rd_cfg(1, v);
            if (v !== 32'hFFFF_FFFF)
                $fatal(1, "PCI disabled bus=%0d read=%h", bus, v);
        end
        if (fail_cnt != 0)
            $fatal(1, "chip_i440fx_pci_stub_tb FAIL: %0d checks failed", fail_cnt);
        $display("PASS chip_i440fx_pci_stub_tb");
        $finish;
    end

endmodule
