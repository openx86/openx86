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
//  File       : sdram_request_arbiter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:10 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify exclusive SDRAM request ownership.
// ----------------------------------------------------------------------------
//  Description:
//  Applies contention, delayed responses, CPU occupancy and invalid PCI requests.
// ============================================================================

`timescale 1ns/1ps

module sdram_request_arbiter_tb;
    logic clk;
    logic rst_n;
    logic isa_valid;
    logic pci_valid;
    logic pci_addr_valid;
    logic vga_valid;
    logic sdram_busy;
    logic sdram_ready;
    logic isa_selected;
    logic pci_selected;
    logic vga_selected;

    sdram_request_arbiter dut (
        .i_isa_valid      (isa_valid),
        .i_pci_valid      (pci_valid),
        .i_pci_addr_valid (pci_addr_valid),
        .i_vga_valid      (vga_valid),
        .i_sdram_busy     (sdram_busy),
        .i_sdram_ready    (sdram_ready),
        .o_isa_selected   (isa_selected),
        .o_pci_selected   (pci_selected),
        .o_vga_selected   (vga_selected),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check_owner(input logic [2: 0] expected);
        #1;
        if ({isa_selected, pci_selected, vga_selected} !== expected)
            $fatal(1, "FAIL: owner expected=%b actual=%b", expected,
                   {isa_selected, pci_selected, vga_selected});
    endtask

    initial begin
        rst_n          = 1'b0;
        isa_valid      = 1'b0;
        pci_valid      = 1'b0;
        pci_addr_valid = 1'b1;
        vga_valid      = 1'b0;
        sdram_busy     = 1'b0;
        sdram_ready    = 1'b0;
        repeat (2) @(negedge clk);
        rst_n      = 1'b1;
        sdram_busy = 1'b1;
        isa_valid  = 1'b1;
        pci_valid  = 1'b1;
        vga_valid  = 1'b1;
        check_owner(3'b000);
        @(negedge clk);
        sdram_busy  = 1'b0;
        sdram_ready = 1'b1;
        check_owner(3'b000);
        @(negedge clk);
        sdram_ready = 1'b0;
        check_owner(3'b100);
        @(negedge clk);
        sdram_busy = 1'b1;
        check_owner(3'b100);
        @(negedge clk);
        sdram_ready = 1'b1;
        check_owner(3'b100);
        @(negedge clk);
        isa_valid   = 1'b0;
        sdram_ready = 1'b0;
        sdram_busy  = 1'b0;
        check_owner(3'b010);
        @(negedge clk);
        isa_valid = 1'b1;
        check_owner(3'b010);
        sdram_ready = 1'b1;
        @(negedge clk);
        isa_valid      = 1'b0;
        pci_addr_valid = 1'b0;
        sdram_ready    = 1'b0;
        check_owner(3'b010);
        @(negedge clk);
        pci_valid = 1'b0;
        check_owner(3'b001);
        @(negedge clk);
        isa_valid = 1'b1;
        pci_valid = 1'b1;
        check_owner(3'b001);
        sdram_ready = 1'b1;
        @(negedge clk);
        sdram_ready = 1'b0;
        check_owner(3'b100);
        $display("sdram_request_arbiter_tb PASS");
        $finish;
    end
endmodule
