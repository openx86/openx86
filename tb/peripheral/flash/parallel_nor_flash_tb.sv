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
//  File       : parallel_nor_flash_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-24 20:22:51 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify NOR command and pin controller.
// ----------------------------------------------------------------------------
//  Description:
//  Uses the existing flash model to check CFI discovery, read, program and protection.
// ============================================================================

`timescale 1ns/1ps
`include "devices_model/flash/parallel_nor_flash_model.svh"
module parallel_nor_flash_tb;
    logic clk, rst_n, req, ready, writable, done, error;
    logic [1:0] op;
    logic [22:0] addr, pin_addr;
    logic [7:0] wdata, rdata, pin_out, pin_in;
    logic pin_drive, pin_ready, ce_n, oe_n, we_n, flash_rst_n, wp_n;
    parallel_nor_flash #(
        .P_ACCESS_CYCLES  (8),
        .P_RESET_CYCLES   (2500),
        .P_TIMEOUT_CYCLES (1000)
    ) dut (
        .i_req                          (req),
        .i_op                           (op),
        .i_addr                         (addr),
        .i_wdata                        (wdata),
        .o_ready                        (ready),
        .o_writable                     (writable),
        .o_done                         (done),
        .o_error                        (error),
        .o_rdata                        (rdata),
        .o_parallel_nor_flash_phy_addr  (pin_addr),
        .o_parallel_nor_flash_phy_d     (pin_out),
        .o_parallel_nor_flash_phy_d_oe  (pin_drive),
        .i_parallel_nor_flash_phy_d     (pin_in),
        .i_parallel_nor_flash_phy_ready (pin_ready),
        .o_parallel_nor_flash_phy_ce_n  (ce_n),
        .o_parallel_nor_flash_phy_oe_n  (oe_n),
        .o_parallel_nor_flash_phy_we_n  (we_n),
        .o_parallel_nor_flash_phy_rst_n (flash_rst_n),
        .o_parallel_nor_flash_phy_wp_n  (wp_n),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    parallel_nor_flash_model model (
        .i_addr       (pin_addr),
        .i_data       (pin_out),
        .i_drive      (pin_drive),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (flash_rst_n),
        .i_wp_n       (wp_n),
        .i_force_busy (1'b0),
        .o_data       (pin_in),
        .o_ready      (pin_ready)
    );

    initial clk = 1'b0;
    always #10 clk = ~clk;

    task automatic command(input logic [1:0] operation, input logic [22:0] address, input logic [7:0] value);
        op = operation;
        addr = address;
        wdata = value;
        req = 1'b1;
        @(negedge clk);
        req = 1'b0;
        repeat (1000) begin
            if (done)
                break;
            @(negedge clk);
        end
        if (!done)
            $fatal(1, "FAIL: NOR request timeout");
    endtask

    initial begin
        rst_n = 1'b0;
        req = 1'b0;
        op = '0;
        addr = '0;
        wdata = '0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        repeat (10000) begin
            @(negedge clk);
            if (ready)
                break;
        end
        if (!ready || !writable)
            $fatal(1, "FAIL: CFI discovery");
        model.mem[23'h23_0010] = 8'hFF;
        command(2'd0, 23'h23_0010, 8'h0);
        if (error || rdata !== 8'hFF)
            $fatal(1, "FAIL: NOR read");
        command(2'd1, 23'h23_0010, 8'hA5);
        if (error)
            $fatal(1, "FAIL: NOR program");
        command(2'd0, 23'h23_0010, 8'h0);
        if (error || rdata !== 8'hA5)
            $fatal(1, "FAIL: NOR programmed data");
        command(2'd1, 23'h0, 8'h0);
        if (!error)
            $fatal(1, "FAIL: write protection");
        $display("parallel_nor_flash_tb PASS");
        $finish;
    end
endmodule
