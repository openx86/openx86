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
//  File       : bios_external_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for bios_external_model that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  bios_external_model_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify shadow writes and readback through the PC BIOS system window
//    - Verify extended-window aliasing and restoration of ROM data on reset
//  Test Flow:
//    1. Issue accesses via wr_sys and related tasks
//    2. Compare read data using check/check_eq
//    3. Count failures and report a conclusion
//  Key Checkpoints:
//    - Read data matches the shadow or underlying ROM content as appropriate
//    - Failure count is zero
// ============================================================================

// ============================================================================
// bios_external_model testbench: system BIOS window (E0000-FFFFF, 17-bit offset)
// 32-bit write/read, extended ROM window (C0000-DFFFF) alias reads, writes ignored during reset
// ============================================================================
`timescale 1ns/1ps
module bios_external_model_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic [16: 0] sys_off;
    logic [31: 0] sys_rdata;
    logic        sys_we;
    logic [31: 0] sys_wdata;
    logic [16: 0] ext_off;
    logic [31: 0] ext_rdata;
    logic        sys_ready;
    logic        ext_ready;
    logic        vga_we;
    logic [3: 0] vga_wstrb;
    logic [31: 0] vga_wdata;
    logic [31: 0] separate_sys_rdata;
    logic [31: 0] separate_vga_rdata;

    // ============================================================
    // internal signals
    // ============================================================
    int fail_cnt;

    // ============================================================
    // DUT instantiation
    // ============================================================
    bios_external_model dut (
        .clk                 (clk),
        .rst_n               (rst_n),
        .i_sys_bios_byte_off (sys_off),
        .o_sys_bios_rdata    (sys_rdata),
        .i_sys_bios_we       (sys_we),
        .i_sys_bios_wstrb    (4'b1111),
        .i_sys_bios_wdata    (sys_wdata),
        .i_ext_bios_byte_off (ext_off),
        .i_ext_bios_we       (1'b0),
        .i_ext_bios_rom      (1'b0),
        .i_ext_bios_wstrb    (4'b0000),
        .i_ext_bios_wdata    (32'h0),
        .o_ext_bios_rdata    (ext_rdata),
        .o_sys_bios_ready    (sys_ready),
        .o_ext_bios_ready    (ext_ready)
    );

    bios_external_model #(
        .P_SEPARATE_VGA_ROM (1'b1)
    ) dut_separate (
        .clk                 (clk),
        .rst_n               (rst_n),
        .i_sys_bios_byte_off (sys_off),
        .o_sys_bios_rdata    (separate_sys_rdata),
        .i_sys_bios_we       (sys_we),
        .i_sys_bios_wstrb    (4'b1111),
        .i_sys_bios_wdata    (sys_wdata),
        .i_ext_bios_byte_off (ext_off),
        .o_ext_bios_rdata    (separate_vga_rdata),
        .o_ext_bios_ready    (),
        .i_ext_bios_we       (vga_we),
        .i_ext_bios_rom      (1'b0),
        .i_ext_bios_wstrb    (vga_wstrb),
        .i_ext_bios_wdata    (vga_wdata),
        .o_sys_bios_ready    ()
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Toggle the initialized clock every 5 ns; the write task drives its bus
    // signals on falling edges and the DUT samples writes on rising edges.
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Write one system-window word, holding write enable across a rising edge.
    // Verification task wr_sys: perform a verification helper operation.
    // Operation:
    //   - Drive the stimulus/control signals sys_off, sys_wdata, sys_we to their programmed values.
    //   - Advance to the next rising edge of the clock.
    //   - Advance to the next falling edge of the clock.
    task automatic wr_sys(input logic [16: 0] off, input logic [31: 0] d);
        // Stimulus is driven and removed on negedge to avoid racing the DUT sampling edge
        @(negedge clk);
        sys_off   = off;
        sys_wdata = d;
        sys_we    = 1;
        @(posedge clk);
        @(negedge clk);
        sys_we     = 0;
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

    // Compare a 32-bit BIOS read against an expected value and report the result.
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
    // Reset the interface, write shadow words at the reset vector and lower
    // offsets, and verify both system and extended-window reads. Finally seed
    // the underlying ROM, assert reset, and check that shadow data is discarded
    // and writes during reset do not replace the original ROM contents.
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify shadow writes and readback through the PC BIOS system window
    //   - Verify extended-window aliasing and restoration of ROM data on reset
    // Key checkpoints:
    //   - Read data matches the shadow or underlying ROM content as appropriate
    //   - Failure count is zero
    // Test sequence:
    //   - Drive sys_off from 17'h00000.
    //   - Drive sys_wdata from 32'h0.
    //   - Drive ext_off from 17'h00000.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Drive sys_off from 17'h1FFF0.
    //   - Advance to the next falling edge of the clock.
    //   - Invoke check_eq to compare a 32-bit BIOS read against an expected value and report the result.
    //   - Drive sys_off from 17'h00010.
    //   - Drive ext_off from 17'h00010.
    initial begin : main_test
        clk = 1'b0;
        rst_n     = 0;
        sys_off   = 17'h00000;
        sys_wdata = 32'h0;
        sys_we    = 0;
        ext_off   = 17'h00000;
        vga_we    = 1'b0;
        vga_wstrb = 4'b0000;
        vga_wdata = 32'h0;
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // reset-vector region write/read (SeaBIOS shadow write path)
        wr_sys(17'h1FFF0, 32'h12AB_CD34);
        sys_off = 17'h1FFF0;
        @(negedge clk);
        check_eq(sys_rdata, 32'h12AB_CD34, "sys window write/readback at 0x1FFF0");

        // extended ROM window aliases reads of the same image (low 17-bit offset)
        ext_off = 17'h1FFF0;
        @(negedge clk);
        check_eq(ext_rdata, 32'h12AB_CD34, "ext window aliases same image at 0x1FFF0");

        // low-address window write/read
        wr_sys(17'h00010, 32'hAA55_1234);
        sys_off = 17'h00010;
        @(negedge clk);
        check_eq(sys_rdata, 32'hAA55_1234, "sys window write/readback at 0x00010");
        ext_off = 17'h00010;
        @(negedge clk);
        check_eq(ext_rdata, 32'hAA55_1234, "ext window alias at 0x00010");

        // consecutive multi-word write/read
        wr_sys(17'h00200, 32'h1122_3344);
        wr_sys(17'h00204, 32'h5566_7788);
        wr_sys(17'h00208, 32'h99AA_BBCC);
        sys_off = 17'h00200;
        @(negedge clk);
        check_eq(sys_rdata, 32'h1122_3344, "burst word 0 @0x200");
        sys_off = 17'h00204;
        @(negedge clk);
        check_eq(sys_rdata, 32'h5566_7788, "burst word 1 @0x204");
        sys_off = 17'h00208;
        @(negedge clk);
        check_eq(sys_rdata, 32'h99AA_BBCC, "burst word 2 @0x208");

        wr_sys(17'h1FFFE, 32'hDEAD_BEEF);
        sys_off = 17'h1FFFE;
        ext_off = 17'h1FFFE;
        @(negedge clk);
        check_eq(sys_rdata, 32'hDEAD_BEEF, "word wraps at ROM boundary");
        check_eq(ext_rdata, 32'hDEAD_BEEF, "wrapped word visible in external window");
        sys_off = 17'h00000;
        @(negedge clk);
        check(sys_rdata[15:0] == 16'hDEAD, "wrapped bytes visible at start");
        // Reset discards the shadow and exposes the original ROM bytes.
        {dut.mem[17'h00033], dut.mem[17'h00032],
         dut.mem[17'h00031], dut.mem[17'h00030]} = 32'h4433_2211;
        wr_sys(17'h00030, 32'h1111_1111);
        rst_n = 0;
        wr_sys(17'h00030, 32'h2222_2222);
        rst_n = 1;
        repeat (2) @(posedge clk);
        sys_off = 17'h00030;
        @(negedge clk);
        check_eq(sys_rdata, 32'h4433_2211, "reset restores ROM and ignores writes");

        // Write every aligned word before reading both aliases to detect address aliasing.
        for (int word_idx = 0; word_idx < 32768; word_idx++)
            wr_sys(17'(word_idx * 4), 32'hA5C3_0000 ^ 32'(word_idx * 4));
        for (int word_idx = 0; word_idx < 32768; word_idx++) begin
            sys_off = 17'(word_idx * 4);
            ext_off = 17'(word_idx * 4);
            @(negedge clk);
            if (sys_rdata !== (32'hA5C3_0000 ^ 32'(word_idx * 4)) ||
                ext_rdata !== (32'hA5C3_0000 ^ 32'(word_idx * 4)))
                $fatal(1, "BIOS word %0d sys=%h ext=%h", word_idx, sys_rdata, ext_rdata);
        end

        {dut_separate.vga_mem[17'h00103], dut_separate.vga_mem[17'h00102],
         dut_separate.vga_mem[17'h00101], dut_separate.vga_mem[17'h00100]} = 32'h4433_2211;
        wr_sys(17'h00100, 32'h8877_6655);
        sys_off = 17'h00100;
        ext_off = 17'h00100;
        @(negedge clk);
        check_eq(separate_sys_rdata, 32'h8877_6655, "separate system shadow");
        check_eq(separate_vga_rdata, 32'h4433_2211, "VGA ROM independent of system shadow");
        vga_we = 1'b1;
        vga_wstrb = 4'b0101;
        vga_wdata = 32'hddcc_bbaa;
        @(negedge clk);
        vga_we = 1'b0;
        check_eq(separate_vga_rdata, 32'h44cc_22aa, "VGA shadow byte enables");
        check_eq(separate_sys_rdata, 32'h8877_6655, "VGA write leaves system shadow intact");
        rst_n = 1'b0;
        @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        check_eq(separate_vga_rdata, 32'h4433_2211, "reset restores VGA ROM");

        if (!sys_ready || !ext_ready)
            $fatal(1, "bios_external_model ready must stay asserted");
        if (fail_cnt != 0)
            $fatal(1, "bios_external_model_tb FAIL: %0d checks failed", fail_cnt);
        $display("PASS bios_external_model_tb");
        $finish;
    end

endmodule
