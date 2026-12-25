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
//  File        : tb_fdc_top.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM top for the fdc controller
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM testbench top binding chip_82077_fdc to isa_if and fdc_media_if and
//  starting the chipset FDC tests when selected by plusarg.
// ============================================================================

`timescale 1ns / 1ps

module tb_fdc_top;
    import uvm_pkg::*;
    import uvm_chipset_extra_pkg::*;
    logic clk, rst_n;
    isa_if u_if (.*);
    fdc_media_if media ();
    chip_82077_fdc u_dut (
        .i_cs_n            (u_if.cs_n),
        .i_rd_n            (u_if.rd_n),
        .i_wr_n            (u_if.wr_n),
        .i_a               (u_if.addr[2:0]),
        .i_d               (u_if.d_in),
        .o_d               (u_if.d_out),
        .o_irq             (),
        .o_drq             (),
        .o_dma_data        (),
        .i_dack            (1'b0),
        .i_tc              (1'b0),
        .i_dma_data        (8'h00),
        .o_media_req       (),
        .o_media_we        (),
        .o_media_lba       (),
        .i_media_ready     (media.ready),
        .i_media_present   (media.present),
        .i_media_writable  (media.writable),
        .i_media_done      (media.done),
        .i_media_error     (media.error),
        .o_media_byte_addr (),
        .o_media_byte_we   (),
        .o_media_wdata     (),
        .i_media_rdata     (8'h00),
        .clk               (clk),
        .rst_n             (rst_n)
    );
    initial begin
        if ($test$plusargs("CHIPSET_UVM_FDC")) begin
            uvm_config_db#(virtual isa_if)::set(null, "*", "vif", u_if);
            uvm_config_db#(virtual fdc_media_if)::set(null, "*", "media", media);
            run_test();
        end
    end
    always #5 begin
        if ($test$plusargs("CHIPSET_UVM_FDC"))
            clk = ~clk;
    end
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
