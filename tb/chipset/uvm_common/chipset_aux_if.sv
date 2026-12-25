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
//  File        : chipset_aux_if.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Sideband signals and PCI configuration bus for UVM tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: interfaces collecting sysport sideband pins,
//  FDC media handshake signals and the PCI configuration access bus.
// ============================================================================

interface sysport_pins_if;
    logic timer_out;
    logic a20_en;
    logic fast_reset;
    logic speaker;
endinterface

interface fdc_media_if;
    logic present;
    logic ready;
    logic writable;
    logic done;
    logic error;
endinterface

interface pci_cfg_if (input logic clk, input logic rst_n);
    logic         cs_n;
    logic         rd_n;
    logic         wr_n;
    logic         addr_n;
    logic [31: 0] wdata;
    logic [31: 0] rdata;

    initial begin
        cs_n   = 1'b1;
        rd_n   = 1'b1;
        wr_n   = 1'b1;
        addr_n = 1'b0;
        wdata  = 32'h0000_0000;
    end

    task automatic write_cfg(input logic select_data, input logic [31: 0] data);
        @(negedge clk);
        cs_n   = 1'b0;
        wr_n   = 1'b0;
        addr_n = select_data;
        wdata  = data;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
    endtask

    task automatic read_cfg(input logic select_data, output logic [31: 0] data);
        @(negedge clk);
        cs_n   = 1'b0;
        rd_n   = 1'b0;
        addr_n = select_data;
        @(posedge clk);
        #1;
        data = rdata;
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
    endtask
endinterface
