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
//  File        : sdram_controller_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Byte-enable RMW and aligned dword write for sdram_controller
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: Byte-enable RMW and aligned dword write for sdram_controller.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify byte-enable RMW and aligned dword writes of the SDRAM controller
//    - Verify adjacent-dword and extended-RAM read/write correctness
//  Test Flow:
//    1. Perform aligned dword write/read round-trips via do_write/do_read
//    2. Perform byte-0/halfword RMW and check adjacent dwords are not corrupted
//    3. Verify readback of the extended RAM tail and the last word
//  Key Checkpoints:
//    - RMW does not corrupt adjacent bytes/dwords
//    - All readback values match written values
// ============================================================================

`timescale 1ns/1ns

module sdram_controller_tb;

    logic         clk;
    logic         rst_n;
    logic         en;
    logic         we;
    logic [23: 0] addr_off;
    logic [31: 0] wdata;
    logic [ 3: 0] be_n;
    logic [31: 0] rdata;
    logic         ready;
    logic         busy;
    logic         phy_clk, phy_cke, phy_cs_n, phy_ras_n, phy_cas_n, phy_we_n;
    logic [ 1: 0] phy_ba;
    logic [12: 0] phy_a;
    logic [ 1: 0] phy_dqm;
    logic [15: 0] phy_dq_out;
    logic         phy_dq_oe;
    logic [15: 0] phy_dq_in;

    integer cycles;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    sdram_controller #(
        .CLK_HZ             (50_000_000),
        .INIT_WAIT_CYCLES   (4),
        .P_BEHAVIORAL_MEM   (1'b1),
        .P_BEHAVIORAL_WORDS (16 * 1024 * 1024 / 4),
        .REFRESH_CYCLES     (10000)
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .i_en           (en),
        .i_we           (we),
        .i_addr_off     (addr_off),
        .i_wdata        (wdata),
        .i_be_n         (be_n),
        .o_rdata        (rdata),
        .o_ready        (ready),
        .o_busy         (busy),
        .o_sdram_clk    (phy_clk),
        .o_sdram_cke    (phy_cke),
        .o_sdram_cs_n   (phy_cs_n),
        .o_sdram_ras_n  (phy_ras_n),
        .o_sdram_cas_n  (phy_cas_n),
        .o_sdram_we_n   (phy_we_n),
        .o_sdram_ba     (phy_ba),
        .o_sdram_a      (phy_a),
        .o_sdram_dqm    (phy_dqm),
        .o_sdram_dq_out (phy_dq_out),
        .o_sdram_dq_oe  (phy_dq_oe),
        .i_sdram_dq_in  (phy_dq_in)
    );

    // Wait for the SDRAM controller to assert ready within a bounded cycle count.
    // Operation:
    //   - Loop while !ready && cycles < 200 holds, stepping through the operation until completion.
    //   - Drive cycles from cycles + 1.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    task automatic wait_ready;
        begin
            cycles = 0;

            // While block: Repeat the loop body while !ready && cycles < 200 holds, advancing state each iteration until it fails.
            while (!ready && cycles < 200) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            if (!ready) begin
                $display("FAIL: timeout waiting for ready");
                $fatal(1);
            end
            @(posedge clk);
            en = 1'b0;
        end
    endtask

    // Drive one masked write transaction and wait for completion.
    // Operation:
    //   - Drive the stimulus/control signals en, we, addr_off, wdata, be_n to their programmed values.
    //   - Advance to the next rising edge of the clock.
    task automatic do_write (
        input  logic [23: 0] a,
        input  logic [31: 0] d,
        input  logic [ 3: 0] ben
    );
        begin
            @(posedge clk);
            en       = 1'b1;
            we       = 1'b1;
            addr_off = a;
            wdata    = d;
            be_n     = ben;
            @(posedge clk);
            wait_ready();
        end
    endtask

    // Drive one read transaction and capture the returned dword.
    // Operation:
    //   - Drive the stimulus/control signals en, we, addr_off to their programmed values.
    //   - Drive be_n from 4'h0.
    //   - Advance to the next rising edge of the clock.
    task automatic do_read (
        input  logic [23: 0] a,
        output logic [31: 0] d
    );
        begin
            @(posedge clk);
            en       = 1'b1;
            we       = 1'b0;
            addr_off = a;
            be_n     = 4'h0;
            @(posedge clk);
            wait_ready();
            d = rdata;
        end
    endtask

    logic [31: 0] got;

    // Verify aligned and byte-masked writes, reads, and adjacent-word integrity.
    // Verification objectives:
    //   - Verify byte-enable RMW and aligned dword writes of the SDRAM controller
    //   - Verify adjacent-dword and extended-RAM read/write correctness
    // Key checkpoints:
    //   - RMW does not corrupt adjacent bytes/dwords
    //   - All readback values match written values
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, en, we to their programmed values.
    //   - Drive addr_off from 24'h0.
    //   - Drive wdata from 32'h0.
    //   - Drive be_n from 4'h0.
    //   - Drive phy_dq_in from 16'h0.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    //   - Invoke do_read to drive one read transaction and capture the returned dword.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        clk       = 1'b0;
        rst_n     = 1'b0;
        en        = 1'b0;
        we        = 1'b0;
        addr_off  = 24'h0;
        wdata     = 32'h0;
        be_n      = 4'h0;
        phy_dq_in = 16'h0;
        #20 rst_n = 1'b1;

        // Wait for init to reach idle
        repeat (40) @(posedge clk);

        // Aligned dword write
        do_write(24'h100, 32'hAABB_CCDD, 4'b0000);
        do_read(24'h100, got);
        if (got !== 32'hAABB_CCDD) begin
            $display("FAIL dword: got %08h", got);
            $fatal(1);
        end

        // STOSB-style: write only byte 0, preserve others
        do_write(24'h100, 32'h0000_0011, 4'b1110);
        do_read(24'h100, got);
        if (got !== 32'hAABB_CC11) begin
            $display("FAIL byte0 RMW: got %08h", got);
            $fatal(1);
        end

        // IVT word at offset 2 within dword (bytes 2-3)
        do_write(24'h100, 32'h2233_0000, 4'b0011);
        do_read(24'h100, got);
        if (got !== 32'h2233_CC11) begin
            $display("FAIL halfword RMW: got %08h", got);
            $fatal(1);
        end

        // Adjacent IVT word at next dword should be untouched after byte stores there
        do_write(24'h104, 32'hDEAD_BEEF, 4'b0000);
        do_write(24'h104, 32'h0000_00AA, 4'b1110);
        do_read(24'h104, got);
        if (got !== 32'hDEAD_BEAA) begin
            $display("FAIL adjacent dword byte: got %08h", got);
            $fatal(1);
        end
        do_read(24'h100, got);
        if (got !== 32'h2233_CC11) begin
            $display("FAIL neighbor clobber: got %08h", got);
            $fatal(1);
        end

        // Addresses above 1 MiB must retain their high address bits.
        do_write(24'h10_0100, 32'h0123_4567, 4'b0000);
        do_write(24'hFF_FFFC, 32'h89AB_CDEF, 4'b0000);
        do_read(24'h10_0100, got);
        if (got !== 32'h0123_4567)
            $fatal(1, "FAIL extended RAM readback: got %08h", got);
        do_read(24'hFF_FFFC, got);
        if (got !== 32'h89AB_CDEF)
            $fatal(1, "FAIL last RAM word: got %08h", got);
        do_read(24'h00_0100, got);
        if (got !== 32'h2233_CC11)
            $fatal(1, "FAIL extended RAM aliased low RAM: got %08h", got);

        $display("PASS sdram_controller_tb");
        $finish;
    end

endmodule
