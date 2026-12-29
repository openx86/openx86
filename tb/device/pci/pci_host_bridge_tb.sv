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
//  File       : pci_host_bridge_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self checking PCI configuration access test.
// ----------------------------------------------------------------------------
//  Description:
//  Exercises the host address latch and a test function with memory, I/O and
//  ROM BARs. Checks byte writes, status clearing, relocation and missing
//  functions.
// ============================================================================
`timescale 1ns/1ps
module pci_host_bridge_tb;

    logic clk;
    logic rst_n;
    logic cs_n;
    logic rd_n;
    logic wr_n;
    logic [2: 0] port_addr;
    logic [3: 0] be_n;
    logic [31: 0] wdata;
    logic [31: 0] rdata;
    logic cfg_valid;
    logic cfg_write;
    logic [23: 0] cfg_addr;
    logic [3: 0] cfg_be;
    logic [31: 0] cfg_wdata;
    logic [31: 0] cfg_rdata;
    logic [31: 0] function_rdata;
    logic function_sel;
    logic [2: 0] command;
    logic [191: 0] bars;
    logic [31: 0] rom_base;
    logic rom_enable;
    logic [7: 0] interrupt_line;
    logic [15: 0] status_set;
    logic interrupt_pending;
    logic [31: 0] result;

    always #5 clk = ~clk;

    pci_config_router #(
        .P_FUNCTION_COUNT (1),
        .P_BDFS           (16'h0010)
    ) router (
        .i_valid          (cfg_valid),
        .i_addr           (cfg_addr),
        .i_function_rdata (function_rdata),
        .o_select         (function_sel),
        .o_rdata          (cfg_rdata)
    );

    pci_host_bridge dut (
        .i_cs_n      (cs_n),
        .i_rd_n      (rd_n),
        .i_wr_n      (wr_n),
        .i_port      (port_addr),
        .i_be_n      (be_n),
        .i_wdata     (wdata),
        .o_rdata     (rdata),
        .o_cfg_valid (cfg_valid),
        .o_cfg_write (cfg_write),
        .o_cfg_addr  (cfg_addr),
        .o_cfg_be    (cfg_be),
        .o_cfg_wdata (cfg_wdata),
        .i_cfg_rdata (cfg_rdata),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    pci_config_function #(
        .P_VENDOR_ID        (16'h1234),
        .P_DEVICE_ID        (16'h5678),
        .P_CLASS_CODE       (24'h030000),
        .P_BAR_MASKS        ({128'h0, 32'hFFFF_FFC0, 32'hFFF0_0000}),
        .P_BAR_IO           (6'b000010),
        .P_BAR_PREFETCH     (6'b000001),
        .P_ROM_MASK         (32'hFFFF_8000),
        .P_INTERRUPT_PIN    (8'h01)
    ) function_dut (
        .i_select         (function_sel),
        .i_write          (cfg_write),
        .i_reg            (cfg_addr[7: 2]),
        .i_be             (cfg_be),
        .i_wdata          (cfg_wdata),
        .i_status_set     (status_set),
        .i_interrupt      (interrupt_pending),
        .o_rdata          (function_rdata),
        .o_command        (command),
        .o_bar_base       (bars),
        .o_rom_base       (rom_base),
        .o_rom_enable     (rom_enable),
        .o_interrupt_line (interrupt_line),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    task automatic write_port(input logic [2: 0] port_num,
                              input logic [3: 0] enables_n,
                              input logic [31: 0] data);
        @(negedge clk);
        cs_n = 1'b0;
        wr_n = 1'b0;
        rd_n = 1'b1;
        port_addr = port_num;
        be_n = enables_n;
        wdata = data;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
    endtask

    task automatic read_port(input logic [2: 0] port_num,
                             input logic [3: 0] enables_n,
                             output logic [31: 0] data);
        @(negedge clk);
        cs_n = 1'b0;
        rd_n = 1'b0;
        wr_n = 1'b1;
        port_addr = port_num;
        be_n = enables_n;
        #1 data = rdata;
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
    endtask

    task automatic check(input logic [31: 0] actual,
                         input logic [31: 0] expected);
        if (actual !== expected)
            $fatal(1, "FAIL expected %08h got %08h", expected, actual);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        cs_n = 1'b1;
        rd_n = 1'b1;
        wr_n = 1'b1;
        port_addr = 3'h0;
        be_n = 4'hF;
        wdata = 32'h0;
        status_set = 16'h0;
        interrupt_pending = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        write_port(3'h0, 4'h0, 32'h8000_1000);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h5678_1234);
        read_port(3'h5, 4'hE, result);
        check({24'h0, result[7: 0]}, 32'h0000_0012);
        write_port(3'h0, 4'h0, 32'h8000_1004);
        write_port(3'h4, 4'hE, 32'h0000_0007);
        if (command !== 3'b111)
            $fatal(1, "FAIL command byte enable");
        write_port(3'h0, 4'h0, 32'h8000_1010);
        write_port(3'h4, 4'h0, 32'hFFFF_FFFF);
        read_port(3'h4, 4'h0, result);
        check(result, 32'hFFF0_0008);
        write_port(3'h4, 4'h0, 32'hE100_0000);
        read_port(3'h4, 4'h0, result);
        check(result, 32'hE100_0008);
        check(bars[31: 0], 32'hE100_0000);
        write_port(3'h0, 4'h0, 32'h8000_1014);
        write_port(3'h4, 4'h0, 32'hFFFF_FFFF);
        read_port(3'h4, 4'h0, result);
        check(result, 32'hFFFF_FFC1);
        write_port(3'h0, 4'h0, 32'h8000_1030);
        write_port(3'h4, 4'h0, 32'hD000_0001);
        check(rom_base, 32'hD000_0000);
        if (!rom_enable)
            $fatal(1, "FAIL ROM enable");
        @(negedge clk);
        status_set = 16'h2000;
        interrupt_pending = 1'b1;
        @(negedge clk);
        status_set = 16'h0000;
        write_port(3'h0, 4'h0, 32'h8000_1004);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h2008_0007);
        write_port(3'h7, 4'hE, 32'h0000_0020);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h0008_0007);
        write_port(3'h0, 4'h0, 32'h8000_1800);
        read_port(3'h4, 4'h0, result);
        check(result, 32'hFFFF_FFFF);
        write_port(3'h0, 4'h0, 32'h0000_1000);
        read_port(3'h4, 4'h0, result);
        check(result, 32'hFFFF_FFFF);
        write_port(3'h0, 4'h0, 32'h8000_0000);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h1237_8086);
        read_port(3'h0, 4'h0, result);
        check(result, 32'h8000_0000);
        write_port(3'h0, 4'h0, 32'h8000_0008);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h0600_0000);
        write_port(3'h0, 4'h0, 32'h8000_002C);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h1100_1AF4);
        write_port(3'h0, 4'h0, 32'h8000_0058);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h1111_1000);
        write_port(3'h4, 4'h0, 32'h3322_1100);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h3322_1100);
        write_port(3'h0, 4'h0, 32'h8000_005C);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h1111_1111);
        write_port(3'h4, 4'h0, 32'h0403_0201);
        read_port(3'h4, 4'h0, result);
        check(result, 32'h0403_0201);
        for (int bus = 0; bus < 256; bus++)
            for (int dev = 0; dev < 32; dev++)
                for (int fn = 0; fn < 8; fn++) begin
                    write_port(3'h0, 4'h0, 32'h8000_0000 | (32'(bus) << 16) |
                               (32'(dev) << 11) | (32'(fn) << 8));
                    read_port(3'h4, 4'h0, result);
                    check(result, bus == 0 && fn == 0 && dev == 0 ? 32'h1237_8086 :
                                  bus == 0 && fn == 0 && dev == 2 ? 32'h5678_1234 : 32'hFFFF_FFFF);
                end
        $display("pci_host_bridge_tb PASS");
        $finish;
    end
endmodule
