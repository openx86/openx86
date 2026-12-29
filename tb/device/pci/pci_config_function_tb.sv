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
//  File       : pci_config_function_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI function register bank test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks reset values, BAR masking, command enables, status write one to
//  clear and interrupt line writes.
// ============================================================================
`timescale 1ns/1ps
module pci_config_function_tb;

    logic clk;
    logic rst_n;
    logic sel;
    logic wr;
    logic [5: 0] reg_num;
    logic [3: 0] be;
    logic [31: 0] wdata;
    logic [31: 0] rdata;
    logic [15: 0] status_set;
    logic irq;
    logic [2: 0] command;
    logic [191: 0] bars;
    logic [31: 0] rom_base;
    logic rom_enable;
    logic [7: 0] line;

    always #5 clk = ~clk;

    pci_config_function #(
        .P_VENDOR_ID (16'h1234),
        .P_DEVICE_ID (16'h5678),
        .P_CLASS_CODE (24'h010100),
        .P_BAR_MASKS ({160'h0, 32'hFFFF_FFF0}),
        .P_BAR_IO (6'b000001)
    ) dut (
        .i_select         (sel),
        .i_write          (wr),
        .i_reg            (reg_num),
        .i_be             (be),
        .i_wdata          (wdata),
        .i_status_set     (status_set),
        .i_interrupt      (irq),
        .o_rdata          (rdata),
        .o_command        (command),
        .o_bar_base       (bars),
        .o_rom_base       (rom_base),
        .o_rom_enable     (rom_enable),
        .o_interrupt_line (line),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    task automatic write_reg(input logic [5: 0] address,
                             input logic [3: 0] enables,
                             input logic [31: 0] data);
        @(negedge clk);
        sel = 1'b1;
        wr = 1'b1;
        reg_num = address;
        be = enables;
        wdata = data;
        @(negedge clk);
        wr = 1'b0;
    endtask

    task automatic check_reg(input logic [5: 0] address,
                             input logic [31: 0] expected);
        @(negedge clk);
        sel = 1'b1;
        wr = 1'b0;
        reg_num = address;
        #1;
        if (rdata !== expected)
            $fatal(1, "FAIL register %h expected %h got %h", address, expected, rdata);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        sel = 1'b0;
        wr = 1'b0;
        reg_num = 6'h00;
        be = 4'h0;
        wdata = 32'h0;
        status_set = 16'h0;
        irq = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        check_reg(6'h00, 32'h5678_1234);
        check_reg(6'h02, 32'h0101_0000);
        write_reg(6'h04, 4'hF, 32'hFFFF_FFFF);
        check_reg(6'h04, 32'hFFFF_FFF1);
        write_reg(6'h04, 4'hF, 32'h0000_C001);
        check_reg(6'h04, 32'h0000_C001);
        write_reg(6'h01, 4'h1, 32'h0000_0005);
        if (command !== 3'b101)
            $fatal(1, "FAIL command");
        @(negedge clk);
        status_set = 16'h8100;
        @(negedge clk);
        status_set = 16'h0000;
        check_reg(6'h01, 32'h8100_0005);
        write_reg(6'h01, 4'h8, 32'h0100_0000);
        check_reg(6'h01, 32'h8000_0005);
        write_reg(6'h0F, 4'h1, 32'h0000_000B);
        check_reg(6'h0F, 32'h0000_000B);
        check_reg(6'h0C, 32'h0000_0000);
        sel = 1'b0;
        #1;
        if (rdata !== 32'hFFFF_FFFF)
            $fatal(1, "FAIL unselected function");
        $display("pci_config_function_tb PASS");
        $finish;
    end
endmodule
