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
//  File       : pci_config_router_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI BDF selection test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks valid requests, independent function selection and unmapped
//  configuration reads.
// ============================================================================
`timescale 1ns/1ps

module pci_config_router_tb;

    logic valid;
    logic [23: 0] addr;
    logic [1: 0] sel;
    logic [31: 0] rdata;

    pci_config_router dut (
        .i_valid          (valid),
        .i_addr           (addr),
        .i_function_rdata ({32'hAABB_CCDD, 32'h1234_5678}),
        .o_select         (sel),
        .o_rdata          (rdata)
    );

    task automatic check(input logic [23: 0] address,
                         input logic enable,
                         input logic [1: 0] expected_sel,
                         input logic [31: 0] expected_data);
        addr = address;
        valid = enable;
        #1;
        if (sel !== expected_sel || rdata !== expected_data)
            $fatal(1, "FAIL address %h select %h data %h", addr, sel, rdata);
    endtask

    initial begin
        check(24'h0010FC, 1'b1, 2'b01, 32'h1234_5678);
        check(24'h001800, 1'b1, 2'b10, 32'hAABB_CCDD);
        check(24'h011000, 1'b1, 2'b00, 32'hFFFF_FFFF);
        check(24'h001100, 1'b1, 2'b00, 32'hFFFF_FFFF);
        check(24'h001000, 1'b0, 2'b00, 32'hFFFF_FFFF);
        $display("pci_config_router_tb PASS");
        $finish;
    end
endmodule
