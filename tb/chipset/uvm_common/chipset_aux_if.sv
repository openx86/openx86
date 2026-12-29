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
//  File       : chipset_aux_if.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: interfaces collecting sysport sideband pins,
//  FDC media handshake signals and the PCI configuration access bus.
// ----------------------------------------------------------------------------
//  Description:
//  Sideband signals and PCI configuration bus for UVM tests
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
