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
//  File        : tb_pci_top.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM top for the pci controller
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM testbench top binding pci_host_bridge to pci_cfg_if and starting
//  the chipset PCI tests when selected by plusarg.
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
