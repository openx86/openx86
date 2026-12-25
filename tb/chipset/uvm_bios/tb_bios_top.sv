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
//  File        : tb_bios_top.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Top-level testbench for chip_pc_bios_eeprom UVM environment
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Top-level testbench for chip_pc_bios_eeprom
//  UVM environment.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Serve as the top level for chip_pc_bios_eeprom UVM verification, connecting clocks, reset, the DUT, and the virtual interface
//    - Load the ROM/data required by the test and launch the UVM test
//  Test Flow:
//    1. Generate the clock and apply a deterministic reset sequence
//    2. Instantiate the interface and DUT and set the virtual interface through the config DB
//    3. Initialize DUT ROM/memory and call run_test to start the selected test
//  Key Checkpoints:
//    - Clock, reset, and interface connections are correct
//    - The test selected by run_test terminates normally
// ============================================================================

`timescale 1ns / 1ps

module tb_bios_top;

    import uvm_pkg::*;
    import uvm_bios_pkg::*;

    logic clk;
    logic rst_n;

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 begin
`ifdef OPENX86_UVM_COMBINED
        if ($test$plusargs("CHIPSET_UVM_BIOS"))
`endif
            clk = ~clk;
    end

    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Wait for 5 negedge clk events before proceeding.
    initial begin
        clk   = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end

    bios_if u_if (
        .clk   (clk),
        .rst_n (rst_n)
    );

    chip_pc_bios_eeprom u_dut (
        .i_sys_bios_byte_off ( u_if.sys_bios_off ),
        .o_sys_bios_rdata    (u_if.sys_bios_data),
        .i_sys_bios_we       (u_if.sys_we),
        .i_sys_bios_wdata    (u_if.sys_wdata),
        .i_ext_bios_byte_off ( u_if.ext_bios_off ),
        .o_ext_bios_rdata    ( u_if.ext_bios_data ),
        .clk                 ( clk ),
        .rst_n               ( rst_n )
    );

    // Preload the ROM image, publish the virtual interface, and start the UVM test.
    // Operation:
    //   - Drive u_dut.mem[0] from 8'h11.
    //   - Drive u_dut.mem[1] from 8'h22.
    //   - Drive u_dut.mem[2] from 8'h33.
    //   - Drive u_dut.mem[3] from 8'h44.
    //   - Drive u_dut.mem[131068] from 8'hAA.
    //   - Drive u_dut.mem[131069] from 8'hBB.
    //   - Drive u_dut.mem[131070] from 8'hCC.
    //   - Drive u_dut.mem[131071] from 8'hDD.
    //   - Retrieve or publish the virtual interface / configuration object through the UVM config DB.
    initial begin
        for (int i = 0; i < 131072; i++)
            u_dut.mem[i] = 8'hFF;
        u_dut.mem[0]      = 8'h11;
        u_dut.mem[1]      = 8'h22;
        u_dut.mem[2]      = 8'h33;
        u_dut.mem[3]      = 8'h44;
        u_dut.mem[131068] = 8'hAA;
        u_dut.mem[131069] = 8'hBB;
        u_dut.mem[131070] = 8'hCC;
        u_dut.mem[131071] = 8'hDD;
`ifdef OPENX86_UVM_COMBINED
        if ($test$plusargs("CHIPSET_UVM_BIOS")) begin
`endif
            uvm_config_db#(virtual bios_if)::set(null, "*", "vif", u_if);
            run_test();
`ifdef OPENX86_UVM_COMBINED
        end
`endif
    end

endmodule
