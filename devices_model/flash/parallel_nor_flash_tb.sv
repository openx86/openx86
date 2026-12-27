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
//  File        : parallel_nor_flash_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Pin-level CFI, NOR write, sector erase, and timeout regression
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for the parallel NOR flash controller checking
//  pin-level CFI reads, program and erase flows and timeout handling against
//  the device model.
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module parallel_nor_flash_tb;

    logic clk, rst_n, req, ready, writable, done, error, force_busy, unknown_cfi;
    logic [ 1: 0] op;
    logic [22: 0] address, phy_addr;
    logic [ 7: 0] wdata, rdata, phy_d, phy_q;
    logic phy_drive, phy_ready, ce_n, oe_n, we_n, reset_n;

    parallel_nor_flash #(
        .P_ACCESS_CYCLES  (4),
        .P_RESET_CYCLES   (4),
        .P_TIMEOUT_CYCLES (48)
    ) dut (
        .i_req                          (req),
        .i_op                           (op),
        .i_addr                         (address),
        .i_wdata                        (wdata),
        .o_ready                        (ready),
        .o_writable                     (writable),
        .o_done                         (done),
        .o_error                        (error),
        .o_rdata                        (rdata),
        .o_parallel_nor_flash_phy_addr  (phy_addr),
        .o_parallel_nor_flash_phy_d     (phy_d),
        .o_parallel_nor_flash_phy_d_oe  (phy_drive),
        .i_parallel_nor_flash_phy_d     (unknown_cfi && phy_addr == 23'h20 ? 8'hFF : phy_q),
        .i_parallel_nor_flash_phy_ready (phy_ready),
        .o_parallel_nor_flash_phy_ce_n  (ce_n),
        .o_parallel_nor_flash_phy_oe_n  (oe_n),
        .o_parallel_nor_flash_phy_we_n  (we_n),
        .o_parallel_nor_flash_phy_rst_n (reset_n),
        .o_parallel_nor_flash_phy_wp_n  (),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    parallel_nor_flash_model flash (
        .i_addr       (phy_addr),
        .i_data       (phy_d),
        .i_drive      (phy_drive),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (reset_n),
        .i_wp_n       (1'b1),
        .i_force_busy (force_busy),
        .o_data       (phy_q),
        .o_ready      (phy_ready)
    );

    always #5 clk = !clk;

    always @(posedge clk) begin
        if (rst_n && !oe_n && (phy_drive || !we_n))
            $fatal(1, "NOR read and write drives overlap");
    end

    task automatic access_nor(
        input  logic [1: 0]  operation,
        input  logic [22: 0] addr,
        input  logic [7: 0]  data,
        input  logic         expect_error
    );
        while (!ready)
            @(negedge clk);
        req     = 1'b1;
        op      = operation;
        address = addr;
        wdata   = data;
        @(negedge clk);
        req = 1'b0;
        while (!done)
            @(negedge clk);
        if (error != expect_error)
            $fatal(1, "NOR op %0d at %h error=%b expected=%b", operation, addr, error, expect_error);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        req = 1'b0;
        force_busy = 1'b0;
        unknown_cfi = 1'b0;
        @(negedge clk);
        flash.mem[23'h22FFFF] = 8'h12;
        flash.mem[23'h240000] = 8'h34;
        rst_n = 1'b1;
        wait (ready);
        @(negedge clk);
        if (!writable)
            $fatal(1, "The CFI probe rejected the 64 KiB geometry");
        access_nor(2'd0, 23'h22FFFF, 8'h00, 1'b0);
        if (rdata != 8'h12)
            $fatal(1, "Incorrect read below journal");
        access_nor(2'd1, 23'h22FFFF, 8'h00, 1'b1);
        access_nor(2'd1, 23'h230001, 8'h56, 1'b0);
        access_nor(2'd0, 23'h230001, 8'h00, 1'b0);
        if (rdata != 8'h56)
            $fatal(1, "NOR program did not persist");
        access_nor(2'd2, 23'h230001, 8'h00, 1'b1);
        access_nor(2'd2, 23'h230000, 8'h00, 1'b0);
        if (flash.mem[23'h230001] != 8'hFF || flash.mem[23'h22FFFF] != 8'h12 ||
            flash.mem[23'h240000] != 8'h34 || flash.erase_count != 1)
            $fatal(1, "NOR erase crossed a block boundary");
        force_busy = 1'b1;
        access_nor(2'd1, 23'h230120, 8'h90, 1'b1);
        force_busy = 1'b0;
        access_nor(2'd0, 23'h230120, 8'h00, 1'b0);
        if (rdata != 8'hFF)
            $fatal(1, "Timed out NOR op returned programmed data");
        rst_n = 1'b0;
        unknown_cfi = 1'b1;
        repeat (8) @(negedge clk);
        rst_n = 1'b1;
        while (!ready)
            @(negedge clk);
        if (writable)
            $fatal(1, "Unknown Flash geometry must disable writes");
        access_nor(2'd1, 23'h230120, 8'h90, 1'b1);
        $display("PASS parallel_nor_flash_tb");
        $finish;
    end

    initial begin
        #8000000;
        $fatal(1, "NOR test timed out");
    end

endmodule
