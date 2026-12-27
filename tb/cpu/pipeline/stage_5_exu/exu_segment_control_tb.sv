// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_segment_control_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify exu_segment_control behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module exu_segment_control_tb;

    logic        [15: 0]                i_eiu_cs_selector;
    logic                               i_eiu_cs_valid;
    logic        [31: 0]                i_eiu_new_eip;
    logic        [31: 0]                i_exu_far_ret_new_esp;
    logic        [31: 0]                i_exu_seg_load_far_offset;
    logic        [15: 0]                i_exu_seg_load_far_selector;
    logic        [ 1: 0]                i_exu_seg_load_op_type;
    logic        [15: 0]                i_exu_seg_load_selector;
    logic        [ 2: 0]                i_exu_seg_load_target_index;
    logic                               i_exu_seg_load_valid;
    logic        [ 1: 0]                i_cpl;
    logic        [31: 0]                i_data_data_read;
    logic                               i_data_ready;
    logic        [31: 0]                i_gdtr_base;
    logic        [15: 0]                i_gdtr_limit;
    logic                               i_protected_mode;
    logic        [31: 0]                o_slu_bus_addr;
    logic                               o_slu_bus_valid;
    logic        [31: 0]                o_slu_bus_wdata;
    logic                               o_slu_bus_we;
    logic                               o_slu_busy;
    logic                               o_slu_far_ret_esp_we;
    logic        [31: 0]                o_slu_far_ret_new_esp_r;
    logic        [31: 0]                o_slu_ip_write_data;
    logic                               o_slu_ip_write_enable;
    logic                               o_slu_ready;
    logic                               o_slu_seg_gp_fault;
    logic                               o_slu_seg_np_fault;
    logic                               o_slu_seg_ss_fault;
    logic        [63: 0]                o_slu_seg_write_descriptor;
    logic                               o_slu_seg_write_enable;
    logic        [ 2: 0]                o_slu_seg_write_index;
    logic        [15: 0]                o_slu_seg_write_selector;
    logic                               clk;
    logic                               rst_n;

    exu_segment_control dut (
        .i_eiu_cs_selector           (i_eiu_cs_selector),
        .i_eiu_cs_valid              (i_eiu_cs_valid),
        .i_eiu_new_eip               (i_eiu_new_eip),
        .i_exu_far_ret_new_esp       (i_exu_far_ret_new_esp),
        .i_exu_seg_load_far_offset   (i_exu_seg_load_far_offset),
        .i_exu_seg_load_far_selector (i_exu_seg_load_far_selector),
        .i_exu_seg_load_op_type      (i_exu_seg_load_op_type),
        .i_exu_seg_load_selector     (i_exu_seg_load_selector),
        .i_exu_seg_load_target_index (i_exu_seg_load_target_index),
        .i_exu_seg_load_valid        (i_exu_seg_load_valid),
        .i_cpl                       (i_cpl),
        .i_data_data_read            (i_data_data_read),
        .i_data_ready                (i_data_ready),
        .i_gdtr_base                 (i_gdtr_base),
        .i_gdtr_limit                (i_gdtr_limit),
        .i_protected_mode            (i_protected_mode),
        .o_slu_bus_addr              (o_slu_bus_addr),
        .o_slu_bus_valid             (o_slu_bus_valid),
        .o_slu_bus_wdata             (o_slu_bus_wdata),
        .o_slu_bus_we                (o_slu_bus_we),
        .o_slu_busy                  (o_slu_busy),
        .o_slu_far_ret_esp_we        (o_slu_far_ret_esp_we),
        .o_slu_far_ret_new_esp_r     (o_slu_far_ret_new_esp_r),
        .o_slu_ip_write_data         (o_slu_ip_write_data),
        .o_slu_ip_write_enable       (o_slu_ip_write_enable),
        .o_slu_ready                 (o_slu_ready),
        .o_slu_seg_gp_fault          (o_slu_seg_gp_fault),
        .o_slu_seg_np_fault          (o_slu_seg_np_fault),
        .o_slu_seg_ss_fault          (o_slu_seg_ss_fault),
        .o_slu_seg_write_descriptor  (o_slu_seg_write_descriptor),
        .o_slu_seg_write_enable      (o_slu_seg_write_enable),
        .o_slu_seg_write_index       (o_slu_seg_write_index),
        .o_slu_seg_write_selector    (o_slu_seg_write_selector),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_eiu_cs_selector = '0;
        i_eiu_cs_valid = '0;
        i_eiu_new_eip = '0;
        i_exu_far_ret_new_esp = '0;
        i_exu_seg_load_far_offset = '0;
        i_exu_seg_load_far_selector = '0;
        i_exu_seg_load_op_type = '0;
        i_exu_seg_load_selector = '0;
        i_exu_seg_load_target_index = '0;
        i_exu_seg_load_valid = '0;
        i_cpl = '0;
        i_data_data_read = '0;
        i_data_ready = '0;
        i_gdtr_base = '0;
        i_gdtr_limit = '0;
        i_protected_mode = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_protected_mode = 1'b1;
        i_exu_seg_load_valid = 1'b1;
        i_exu_seg_load_op_type = 2'b01;
        i_exu_seg_load_target_index = 3'd3;
        i_exu_seg_load_selector = 16'h8;
        i_gdtr_limit = 16'hffff;
        #1;
        if (!o_slu_busy)
            $fatal(1, "FAIL start ownership");
        @(negedge clk);
        #1;
        i_exu_seg_load_valid = 1'b0;
        #1;
        if (!o_slu_busy)
            $fatal(1, "FAIL active ownership");
        i_data_ready = 1'b1;
        repeat (12) @(negedge clk);
        #1;
        if (o_slu_busy)
            $fatal(1, "FAIL segment completion");
        $display("PASS exu_segment_control_tb");
        $finish;
    end

endmodule
