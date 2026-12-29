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
//  File       : pci_bus_arbiter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI arbitration test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks ownership during stalls, round robin completion and response
//  routing under concurrent requests.
// ============================================================================
`timescale 1ns/1ps
module pci_bus_arbiter_tb;

    logic clk;
    logic rst_n;
    logic [2: 0] valid;
    logic [2: 0] wr;
    logic [95: 0] addr;
    logic [95: 0] wdata;
    logic [11: 0] be;
    logic [2: 0] ready;
    logic [2: 0] error;
    logic [95: 0] rdata;
    logic target_valid;
    logic target_write;
    logic [31: 0] target_addr;
    logic [31: 0] target_wdata;
    logic [3: 0] target_be;
    logic target_ready;
    logic target_error;

    always #5 clk = ~clk;

    pci_bus_arbiter dut (
        .i_master_valid (valid),
        .i_master_write (wr),
        .i_master_addr  (addr),
        .i_master_wdata (wdata),
        .i_master_be   (be),
        .o_master_ready (ready),
        .o_master_error (error),
        .o_master_rdata (rdata),
        .o_target_valid (target_valid),
        .o_target_write (target_write),
        .o_target_addr  (target_addr),
        .o_target_wdata (target_wdata),
        .o_target_be    (target_be),
        .i_target_ready (target_ready),
        .i_target_error (target_error),
        .i_target_rdata (32'hDEAD_BEEF),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    task automatic check(input logic [31: 0] address,
                         input logic [2: 0] expected_ready,
                         input logic [2: 0] expected_error);
        #1;
        if (!target_valid || target_addr !== address || ready !== expected_ready ||
            error !== expected_error)
            $fatal(1, "FAIL addr %h ready %b error %b", target_addr, ready, error);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        valid = 3'b000;
        wr = 3'b101;
        addr = {32'h3000, 32'h2000, 32'h1000};
        wdata = {32'h33, 32'h22, 32'h11};
        be = 12'hFFF;
        target_ready = 1'b0;
        target_error = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        valid = 3'b011;
        check(32'h1000, 3'b000, 3'b000);
        @(negedge clk);
        valid = 3'b111;
        check(32'h1000, 3'b000, 3'b000);
        @(negedge clk);
        target_ready = 1'b1;
        target_error = 1'b1;
        check(32'h1000, 3'b001, 3'b001);
        if (!target_write || target_wdata !== 32'h11 || target_be !== 4'hF ||
            rdata[31: 0] !== 32'hDEAD_BEEF)
            $fatal(1, "FAIL response routing");
        @(negedge clk);
        valid = 3'b110;
        target_error = 1'b0;
        check(32'h2000, 3'b010, 3'b000);
        @(negedge clk);
        valid = 3'b100;
        check(32'h3000, 3'b100, 3'b000);
        @(negedge clk);
        valid = 3'b000;
        #1;
        if (target_valid || ready != 3'b000)
            $fatal(1, "FAIL idle");
        $display("pci_bus_arbiter_tb PASS");
        $finish;
    end
endmodule
