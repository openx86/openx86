// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : bios_if.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Interface for chip_pc_bios_eeprom read ports
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Interface for chip_pc_bios_eeprom read ports.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Define the signal interface between chip_pc_bios_eeprom and the UVM verification platform
//    - Encapsulate bus transfer tasks for direct use by the driver and tests
//  Test Flow:
//    1. Declare clock, reset, and address/data/control interface signals
//    2. Drive and sample the bus in transfer/read_window tasks per the chip protocol
//  Key Checkpoints:
//    - Interface signals map one-to-one to the chip_pc_bios_eeprom ports
//    - Timing tasks satisfy the setup/hold requirements of the bus protocol
// ============================================================================

interface bios_if (
    input logic clk,
    input logic rst_n
);

    logic [16: 0] sys_bios_off;
    logic [31: 0] sys_bios_data;
    logic [16: 0] ext_bios_off;
    logic [31: 0] ext_bios_data;
    logic [16: 0] sys_read_address;
    logic [16: 0] ext_read_address;

    always_ff @(negedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sys_bios_off <= 17'd0;
            ext_bios_off <= 17'd0;
        end else begin
            sys_bios_off <= sys_read_address;
            ext_bios_off <= ext_read_address;
        end
    end

    // Functional block: Drive one BIOS window read and sample the returned word.
    task automatic read_window(input logic ext_window,
                               input logic [16: 0] address,
                               output logic [31: 0] data);
        @(posedge clk);
        if (ext_window)
            ext_read_address = address;
        else
            sys_read_address = address;
        @(negedge clk);
        @(posedge clk);
        data = ext_window ? ext_bios_data : sys_bios_data;
    endtask

endinterface
