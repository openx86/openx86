// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : sdcard_controller_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : Disk backend BRAM verification.
//  Description : Self-checking simulation of the sdcard_controller interface.
// ============================================================================

`timescale 1ns/1ps

module sdcard_controller_tb;

    logic clk;
    logic rst_n;
    logic [31: 0] raddr;
    logic [31: 0] waddr;
    logic [7: 0] rdata;
    logic [7: 0] rdata_next;
    logic [7: 0] wdata;
    logic [7: 0] wdata_hi;
    logic we;
    logic we_hi;
    logic ready;
    logic error;

    always #5 clk = ~clk;

    sdcard_controller #(
        .P_BYTE_DEPTH    (1024),
        .P_USE_SDIO_DISK (1'b0)
    ) dut (
        .i_disk_raddr                    (raddr),
        .o_disk_rdata                    (rdata),
        .o_disk_rdata_next               (rdata_next),
        .i_disk_waddr                    (waddr),
        .i_disk_wdata                    (wdata),
        .i_disk_wdata_hi                 (wdata_hi),
        .i_disk_we                       (we),
        .i_disk_we_hi                    (we_hi),
        .i_disk_sector_req               (1'b0),
        .i_disk_sector_write             (1'b0),
        .o_disk_sector_ready             (ready),
        .o_disk_sector_error             (error),
        .o_sdcard_controller_phy_clk     (),
        .o_sdcard_controller_phy_cmd_out (),
        .o_sdcard_controller_phy_cmd_oe  (),
        .i_sdcard_controller_phy_cmd_in  (1'b1),
        .o_sdcard_controller_phy_dat_out (),
        .o_sdcard_controller_phy_dat_oe  (),
        .i_sdcard_controller_phy_dat_in  (4'hF),
        .clk                             (clk),
        .rst_n                           (rst_n)
    );

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        raddr = 0;
        waddr = 32'd512;
        wdata = 8'hA5;
        wdata_hi = 8'h5A;
        we = 1'b0;
        we_hi = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        we = 1'b1;
        we_hi = 1'b1;
        @(negedge clk);
        we = 1'b0;
        we_hi = 1'b0;
        raddr = 32'd512;
        #1;
        if ({rdata_next, rdata} !== 16'h5AA5 || ready || error)
            $fatal(1, "BRAM word read mismatch");
        raddr = 32'd1024;
        #1;
        if ({rdata_next, rdata} !== 16'h0000)
            $fatal(1, "Out of range read mismatch");
        $display("PASS sdcard_controller_tb");
        $finish;
    end

endmodule
