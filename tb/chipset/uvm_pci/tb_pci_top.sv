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
//  File       : tb_pci_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM testbench top binding pci_host_bridge to pci_cfg_if and starting the
//  chipset PCI tests when selected by plusarg.
// ----------------------------------------------------------------------------
//  Description:
//  UVM top for the pci controller
// ============================================================================

`timescale 1ns / 1ps

module tb_pci_top;
    import uvm_pkg::*;
    import uvm_chipset_extra_pkg::*;
    logic clk, rst_n;
    pci_cfg_if u_if (.*);
    pci_host_bridge u_dut (
        .i_cs_n      (u_if.cs_n),
        .i_rd_n      (u_if.rd_n),
        .i_wr_n      (u_if.wr_n),
        .i_port      ({u_if.addr_n, 2'b00}),
        .i_be_n      (4'h0),
        .i_wdata     (u_if.wdata),
        .o_rdata     (u_if.rdata),
        .o_cfg_valid (),
        .o_cfg_write (),
        .o_cfg_addr  (),
        .o_cfg_be    (),
        .o_cfg_wdata (),
        .i_cfg_rdata (32'hFFFF_FFFF),
        .clk         (clk),
        .rst_n       (rst_n)
    );
    initial begin
        if ($test$plusargs("CHIPSET_UVM_PCI")) begin
            uvm_config_db#(virtual pci_cfg_if)::set(null, "*", "vif", u_if);
            run_test();
        end
    end
    always #5 begin
        if ($test$plusargs("CHIPSET_UVM_PCI"))
            clk = ~clk;
    end
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
