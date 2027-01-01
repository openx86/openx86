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
//  File       : chip_mc146818_rtc_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_mc146818_rtc that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_mc146818_rtc_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify MC146818 RTC time/date registers and BCD encoding
//    - Verify NMI masking, SET freeze, periodic interrupt, and flag clearing
//  Test Flow:
//    1. Access index/data registers via set_index/io_write/io_read
//    2. Check NMI mask set/clear, BCD seconds/year/century, and one-second advance in sequence
//    3. Verify SET freeze, UIE expiry generating IRQ, RegC flag set, and flag clearing
//  Key Checkpoints:
//    - Time registers advance correctly per BCD rules
//    - NMI masking and interrupt flag behavior meet the specification
// ============================================================================

// ============================================================================
// chip_mc146818_rtc simulation: small CLK_HZ to accelerate second rollover, SET, BCD year, reading Reg C clears IRQ
// ============================================================================
`timescale 1ns/1ps

module chip_mc146818_rtc_tb;

    // ============================================================
    // parameters
    // ============================================================
    localparam int RTC_HZ = 256; // RTC frequency in Hz

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic        io_valid;
    logic        io_we;
    logic [15: 0] io_addr;
    logic [ 7: 0] io_wdata;
    logic [ 7: 0] io_rdata;
    logic        rtc_irq;
    logic        nmi_mask;

    wire logic rtc_hit = (io_addr == 16'h0070) | (io_addr == 16'h0071);
    logic cs_n;
    logic wr_n;
    logic rd_n;

    assign cs_n    = !(io_valid && rtc_hit);
    assign wr_n    = !(io_valid && io_we && rtc_hit);
    assign rd_n    = !(io_valid && !io_we && rtc_hit);

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_mc146818_rtc #(
        .P_CLK_HZ ( RTC_HZ )
    ) dut (
        .clk        ( clk ),
        .rst_n      ( rst_n ),
        .i_cs_n     ( cs_n ),
        .i_rd_n     ( rd_n ),
        .i_wr_n     ( wr_n ),
        .i_a0       ( io_addr[0] ),
        .i_d        ( io_wdata ),
        .o_d        ( io_rdata ),
        .o_rtc_irq  ( rtc_irq ),
        .o_nmi_mask ( nmi_mask )
    );

    // ============================================================
    // tasks
    // ============================================================
    // Verification task io_write: perform a verification helper operation.
    // Operation:
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr, io_wdata to their programmed values.
    //   - Advance to the next rising edge of the clock.
    task automatic io_write(input logic [15: 0] a, input logic [7: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we = 1'b1;
        io_addr = a;
        io_wdata = d;
        @(negedge clk);
        io_valid = 1'b0;
    endtask
    task automatic io_read(input logic [15: 0] a, output logic [7: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we = 1'b0;
        io_addr = a;
        #1;
        d = io_rdata;
        @(negedge clk);
        io_valid = 1'b0;
    endtask
    // Verification task set_index: perform a verification helper operation.
    // Operation:
    //   - Invoke io_write to perform a verification helper operation.
    task automatic set_index(input logic [ 6: 0] idx);
        io_write(16'h0070, {1'b0, idx});
    endtask

    // Verification task read_data: drive a read transfer and capture the returned data.
    // Operation:
    //   - Invoke io_read to drive an I/O read cycle and capture the returned CMOS register byte.
    task automatic read_data(output logic [ 7: 0] d);
        io_read(16'h0071, d);
    endtask

    // ============================================================
    // test procedure
    // ============================================================
    // Main self-checking stimulus and verification sequence.
    // Verification objectives:
    //   - Verify MC146818 RTC time/date registers and BCD encoding
    //   - Verify NMI masking, SET freeze, periodic interrupt, and flag clearing
    // Key checkpoints:
    //   - Time registers advance correctly per BCD rules
    //   - NMI masking and interrupt flag behavior meet the specification
    // Test sequence:
    //   - Drive the stimulus/control signals rst_n, io_valid, io_we to their programmed values.
    //   - Wait for 4 posedge clk events before proceeding.
    //   - Advance to the next rising edge of the clock.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL reset nmi_mask got %b).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL nmi_mask set got %b).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL nmi_mask clear got %b).
    //   - Invoke set_index to perform a verification helper operation.
    //   - Invoke read_data to drive a read transfer and capture the returned data.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL sec0 got %h).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL year BCD got %h).
    initial begin : main_test
        logic [ 7: 0] v;
        clk = 1'b0;
        rst_n  = 0;
        io_valid = 0;
        io_we    = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        // reset default: NMI enabled (0x70 bit7 = 0)
        if (nmi_mask !== 1'b0)
            $fatal(1, "FAIL reset nmi_mask got %b", nmi_mask);

        // write 0x70 bit7=1 -> NMI masked
        io_write(16'h0070, 8'h80);
        if (nmi_mask !== 1'b1)
            $fatal(1, "FAIL nmi_mask set got %b", nmi_mask);

        // restore NMI enable
        io_write(16'h0070, 8'h00);
        if (nmi_mask !== 1'b0)
            $fatal(1, "FAIL nmi_mask clear got %b", nmi_mask);

        set_index(7'h00);
        read_data(v);
        if (v !== 8'h00)
            $fatal(1, "FAIL sec0 got %h", v);

        set_index(7'h09);
        read_data(v);
        if (v !== 8'h97)
            $fatal(1, "FAIL year BCD got %h", v);

        set_index(7'h32);
        read_data(v);
        if (v !== 8'h19)
            $fatal(1, "FAIL century got %h", v);

        repeat (RTC_HZ + 20) @(posedge clk);
        set_index(7'h00);
        read_data(v);
        if (v !== 8'h01)
            $fatal(1, "FAIL sec after 1s got %h", v);

        io_write(16'h0070, 8'h8B);
        io_write(16'h0071, 8'h82);
        repeat (RTC_HZ + 20) @(posedge clk);
        set_index(7'h00);
        read_data(v);
        if (v !== 8'h01)
            $fatal(1, "FAIL SET freeze sec got %h", v);

        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h02);
        repeat (RTC_HZ + 20) @(posedge clk);
        set_index(7'h00);
        read_data(v);
        if (v !== 8'h02)
            $fatal(1, "FAIL sec after SET clear got %h", v);

        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h12);
        repeat (RTC_HZ + 20) @(posedge clk);
        if (!rtc_irq)
            $fatal(1, "FAIL o_rtc_irq after UIE tick");

        set_index(7'h0C);
        read_data(v);
        if (v[4] !== 1'b1)
            $fatal(1, "FAIL RegC UF bit got %h", v);

        read_data(v);
        if (v !== 8'h00 || rtc_irq !== 1'b0)
            $fatal(1, "FAIL RegC clear got %h irq=%b", v, rtc_irq);

        // Advance across leap day in binary 24-hour mode.
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h86);
        io_write(16'h0070, 8'h32);
        io_write(16'h0071, 8'h20);
        io_write(16'h0070, 8'h09);
        io_write(16'h0071, 8'd0);
        io_write(16'h0070, 8'h08);
        io_write(16'h0071, 8'd2);
        io_write(16'h0070, 8'h07);
        io_write(16'h0071, 8'd28);
        io_write(16'h0070, 8'h04);
        io_write(16'h0071, 8'd23);
        io_write(16'h0070, 8'h02);
        io_write(16'h0071, 8'd59);
        io_write(16'h0070, 8'h00);
        io_write(16'h0071, 8'd59);
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h06);
        repeat (RTC_HZ + 20) @(negedge clk);
        set_index(7'h07);
        read_data(v);
        if (v != 8'd29)
            $fatal(1, "Leap day expected, got %h", v);
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h86);
        io_write(16'h0070, 8'h04);
        io_write(16'h0071, 8'd23);
        io_write(16'h0070, 8'h02);
        io_write(16'h0071, 8'd59);
        io_write(16'h0070, 8'h00);
        io_write(16'h0071, 8'd59);
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h06);
        repeat (RTC_HZ + 20) @(negedge clk);
        set_index(7'h07);
        read_data(v);
        if (v != 8'd1)
            $fatal(1, "March day expected, got %h", v);
        set_index(7'h08);
        read_data(v);
        if (v != 8'd3)
            $fatal(1, "March month expected, got %h", v);
        // Periodic flags latch while masked and assert IRQ when enabled.
        io_write(16'h0070, 8'h0A);
        io_write(16'h0071, 8'h2C);
        set_index(7'h0C);
        read_data(v);
        repeat (20) @(negedge clk);
        read_data(v);
        if (!v[6] || v[7] || rtc_irq)
            $fatal(1, "Masked periodic flag incorrect: %h", v);
        repeat (20) @(negedge clk);
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h46);
        if (!rtc_irq)
            $fatal(1, "Enabling periodic interrupt did not assert IRQ");
        // Wildcard alarms match on every update, even after Reg C is cleared.
        io_write(16'h0070, 8'h01);
        io_write(16'h0071, 8'hC0);
        io_write(16'h0070, 8'h03);
        io_write(16'h0071, 8'hC0);
        io_write(16'h0070, 8'h05);
        io_write(16'h0071, 8'hC0);
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'h26);
        set_index(7'h0C);
        read_data(v);
        repeat (RTC_HZ + 20) @(negedge clk);
        read_data(v);
        if (!v[5] || !v[7] || !rtc_irq)
            $fatal(1, "Alarm flag or IRQ missing: %h", v);
        repeat (RTC_HZ + 20) @(negedge clk);
        read_data(v);
        if (!v[5] || !v[7])
            $fatal(1, "Repeated wildcard alarm missing: %h", v);
        // Freeze calendar updates and cross every CMOS RAM address and byte value.
        io_write(16'h0070, 8'h0B);
        io_write(16'h0071, 8'hA6);
        for (int idx = 14; idx < 128; idx++) begin
            for (int value = 0; value < 256; value++) begin
                set_index(7'(idx));
                io_write(16'h0071, 8'(value));
                read_data(v);
                if (v !== 8'(value))
                    $fatal(1, "RTC RAM index=%h value=%h read=%h", 7'(idx), 8'(value), v);
            end
        end
        for (int idx = 0; idx < 128; idx++) begin
            io_write(16'h0070, 8'h80 | 8'(idx));
            if (!nmi_mask)
                $fatal(1, "RTC NMI mask failed for index %h", 7'(idx));
            set_index(7'(idx));
            if (nmi_mask)
                $fatal(1, "RTC NMI unmask failed for index %h", 7'(idx));
        end
        $display("PASS rtc_mc146818_tb");
        $finish;
    end

endmodule
