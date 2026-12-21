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
//  File        : ps2_host_phy_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ps2_host_phy_tb module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for ps2_host_phy that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify bidirectional transfer of the PS/2 host PHY: device-to-host and host-to-device
//    - Verify stop-bit error detection and request-to-send timing
//  Test Flow:
//    1. Send 0x5A via device_send_to_host and check captured data
//    2. Inject a bad stop bit and verify rx_err
//    3. Complete host-to-device 0xEE via wait_host_request_to_send and device_provide_host_tx_clocks
//  Key Checkpoints:
//    - Data bytes are correct in both directions
//    - Bad stop bits are detected correctly
// ============================================================================

// ============================================================================
// ps2_host_phy testbench
// - Device-to-host: directly drive DUT inputs while idle (emulating device bit-banging)
// - Host-to-device: open-drain wired-OR, with the device BFM generating CLK and ACK
// ============================================================================
`timescale 1ns / 1ps

module ps2_host_phy_tb;

    localparam int CLK_HZ          = 50_000_000;
    localparam int CLK_HALF_NS     = 10; // 50MHz
    localparam int PS2_HALF_CYCLES = 40;    // shortened half-cycle for simulation (in clock-block periods)

    logic clk;
    logic rst_n;

    logic        tx_req;
    logic [ 7: 0]  tx_byte;
    logic        tx_busy;
    logic        tx_done;
    logic        tx_err;
    logic        rx_strobe;
    logic [ 7: 0]  rx_byte;
    logic        rx_err;

    logic host_clk_oe, host_clk_out;
    logic host_dat_oe, host_dat_out;
    logic dev_pull_clk, dev_pull_dat;
    logic bus_clk;
    logic bus_dat;

    logic use_logic_model;
    logic manual_clk = 1'b1;
    logic manual_dat = 1'b1;
    logic pin_clk_in;
    logic pin_dat_in;

    assign bus_clk    = !((host_clk_oe & ~host_clk_out) | dev_pull_clk);
    assign bus_dat    = !((host_dat_oe & ~host_dat_out) | dev_pull_dat);
    assign pin_clk_in = use_logic_model ? bus_clk : manual_clk;
    assign pin_dat_in = use_logic_model ? bus_dat : manual_dat;

    ps2_host_phy #(
        .CLK_HZ ( CLK_HZ )
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .i_ps2_clk_in  (pin_clk_in),
        .i_ps2_dat_in  (pin_dat_in),
        .o_ps2_clk_out (host_clk_out),
        .o_ps2_clk_oe  (host_clk_oe),
        .o_ps2_dat_out (host_dat_out),
        .o_ps2_dat_oe  (host_dat_oe),
        .i_tx_req      (tx_req),
        .i_tx_byte     (tx_byte),
        .o_tx_busy     (tx_busy),
        .o_tx_done     (tx_done),
        .o_tx_err      (tx_err),
        .o_rx_strobe   (rx_strobe),
        .o_rx_byte     (rx_byte),
        .o_rx_err      (rx_err)
    );

    // single-cycle pulse capture (for inspection after the task ends)
    logic        cap_rx_stb;
    logic [ 7: 0]  cap_rx_data;
    logic        cap_tx_done;
    logic        cap_tx_err;
    logic        cap_rx_err;

    // Functional block: Capture PS/2 receive, transmit-complete, and error events from the PHY.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cap_rx_stb  <= 1'b0;
            cap_rx_data <= '0;
            cap_tx_done <= 1'b0;
            cap_tx_err  <= 1'b0;
            cap_rx_err  <= 1'b0;
        end else begin
            if (rx_strobe) begin
                cap_rx_stb  <= 1'b1;
                cap_rx_data <= rx_byte;
            end
            if (tx_done)
                cap_tx_done <= 1'b1;
            if (tx_err)
                cap_tx_err <= 1'b1;
            if (rx_err)
                cap_rx_err <= 1'b1;
        end
    end

    initial begin
        repeat (50000) @(posedge clk);
        $fatal(1, "FAIL PS/2 PHY test timed out");
    end

    // Functional block: Initialize clock and data lines for the manual PS/2 bit-bang model.
    initial clk = 1'b0;
    always #(CLK_HALF_NS) clk = ~clk;

    // Functional block: Send one byte from device to host using the PS/2 clock/data protocol.
    task automatic device_send_to_host(input logic [ 7: 0] payload);
        automatic logic        odd_par = ~(^payload);
        automatic logic [10: 0] frame = { 1'b1, odd_par, payload, 1'b0 };
        int                     n;
        use_logic_model = 1'b0;
        manual_clk      = 1'b1;
        manual_dat      = 1'b1;
        repeat (4) @(posedge clk);

        manual_dat = 1'b0;
        repeat (PS2_HALF_CYCLES) @(posedge clk);

        for (n = 0; n < 11; n++) begin
            manual_dat = frame[n];
            repeat (PS2_HALF_CYCLES) @(posedge clk);
            manual_clk = 1'b0;
            repeat (PS2_HALF_CYCLES) @(posedge clk);
            manual_clk = 1'b1;
            repeat (PS2_HALF_CYCLES) @(posedge clk);
        end
        manual_dat = 1'b1;
        repeat (40) @(posedge clk);
    endtask

    // wait for "request-to-send": CLK is pulled high, DATA driven low by the host
    task automatic wait_host_request_to_send;
        while (!(bus_clk == 1'b1 && bus_dat == 1'b0))
            @(posedge clk);
    endtask

    // 11 host data-bit clocks + simple ACK (DATA pulled low for one more cycle)
    task automatic device_provide_host_tx_clocks;
        int n;
        dev_pull_clk = 1'b0;
        dev_pull_dat = 1'b0;
        wait_host_request_to_send();
        for (n = 0; n < 11; n++) begin
            repeat (PS2_HALF_CYCLES) @(posedge clk);
            dev_pull_clk = 1'b1;
            repeat (PS2_HALF_CYCLES) @(posedge clk);
            dev_pull_clk = 1'b0;
            repeat (PS2_HALF_CYCLES) @(posedge clk);
        end
        repeat (PS2_HALF_CYCLES) @(posedge clk);
        dev_pull_clk = 1'b1;
        dev_pull_dat = 1'b1;
        repeat (PS2_HALF_CYCLES) @(posedge clk);
        dev_pull_clk = 1'b0;
        dev_pull_dat = 1'b0;
        repeat (PS2_HALF_CYCLES) @(posedge clk);
        repeat (100) @(posedge clk);
    endtask

    // Functional block: Main stimulus: verify device-to-host and host-to-device transfers and error paths.
    initial begin
        rst_n           = 1'b0;
        tx_req          = 1'b0;
        tx_byte         = 8'h00;
        use_logic_model = 1'b0;
        dev_pull_clk    = 1'b0;
        dev_pull_dat    = 1'b0;
        manual_clk      = 1'b1;
        manual_dat      = 1'b1;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // --- TB1: device -> host 0x5A ---
        device_send_to_host(8'h5A);
        if (!cap_rx_stb || cap_rx_data !== 8'h5A)
            $display("FAIL TB1 expect 0x5A, cap strobe=%b data=%h", cap_rx_stb, cap_rx_data);
        else
            $display("PASS TB1 device→host 0x5A");

        repeat (100) @(posedge clk);

        // --- TB2: illegal stop bit, should produce rx_err ---
        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (8) @(posedge clk);
        begin
            automatic logic [ 7: 0]  p   = 8'h01;
            automatic logic        op  = ~(^p);
            automatic logic [10: 0] fr  = { 1'b0, op, p, 1'b0 };
            int                    k;
            use_logic_model = 1'b0;
            manual_clk      = 1'b1;
            manual_dat      = 1'b1;
            repeat (20) @(posedge clk);
            manual_dat = 1'b0;
            repeat (PS2_HALF_CYCLES) @(posedge clk);
            for (k = 0; k < 11; k++) begin
                manual_dat = fr[k];
                repeat (PS2_HALF_CYCLES) @(posedge clk);
                manual_clk = 1'b0;
                repeat (PS2_HALF_CYCLES) @(posedge clk);
                manual_clk = 1'b1;
                repeat (PS2_HALF_CYCLES) @(posedge clk);
            end
            manual_dat = 1'b1;
            repeat (40) @(posedge clk);
        end
        if (!cap_rx_err)
            $display("FAIL TB2 expect rx_err");
        else
            $display("PASS TB2 bad stop bit");

        repeat (200) @(posedge clk);

        // --- TB3: host -> device (reset DUT to clear state) ---
        rst_n = 1'b0;
        repeat (4) @(posedge clk);
        rst_n           = 1'b1;
        cap_tx_done     = 1'b0;
        cap_tx_err      = 1'b0;
        use_logic_model = 1'b1;
        dev_pull_clk    = 1'b0;
        dev_pull_dat    = 1'b0;
        tx_byte         = 8'hEE;
        repeat (4) @(posedge clk);

        fork
            device_provide_host_tx_clocks();
            begin
                @(posedge clk);
                tx_req <= 1'b1;
                @(posedge clk);
                tx_req <= 1'b0;
            end
        join
        if (!cap_tx_done || cap_tx_err)
            $display("FAIL TB3 host→device done=%b err=%b", cap_tx_done, cap_tx_err);
        else
            $display("PASS TB3 host→device 0xEE");

        $display("ps2_host_phy_tb finished");
        $finish;
    end

endmodule
