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
//  File        : tb_sysport_top.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM top for the sysport controller
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM testbench top binding chip_pc_sysport to isa_if and sysport_pins_if
//  and starting the chipset system port tests when selected by plusarg.
// ============================================================================

`timescale 1ns / 1ps

module tb_sysport_top;
    import uvm_pkg::*;
    import uvm_chipset_extra_pkg::*;
    logic clk, rst_n;
    isa_if u_if (.*);
    sysport_pins_if pins ();
    chip_pc_sysport u_dut (
        .i_cs_n       (u_if.cs_n),
        .i_rd_n       (u_if.rd_n),
        .i_wr_n       (u_if.wr_n),
        .i_addr       (u_if.addr),
        .i_d          (u_if.d_in),
        .o_d          (u_if.d_out),
        .i_pit_out2   (pins.timer_out),
        .o_a20_en     (pins.a20_en),
        .o_fast_reset (pins.fast_reset),
        .o_speaker    (pins.speaker),
        .clk          (clk),
        .rst_n        (rst_n)
    );
    initial begin
        if ($test$plusargs("CHIPSET_UVM_SYSPORT")) begin
            uvm_config_db#(virtual isa_if)::set(null, "*", "vif", u_if);
            uvm_config_db#(virtual sysport_pins_if)::set(null, "*", "pins", pins);
            run_test();
        end
    end
    always #5 begin
        if ($test$plusargs("CHIPSET_UVM_SYSPORT"))
            clk = ~clk;
    end
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
