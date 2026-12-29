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
//  File        : pci_config_router_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : PCI BDF selection test.
//  Description : Checks valid requests, independent function selection and unmapped configuration reads.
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
