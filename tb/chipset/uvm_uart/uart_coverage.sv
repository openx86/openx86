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
//  File        : uart_coverage.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Functional coverage for chip_ns16550_com
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Functional coverage for chip_ns16550_com.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Collect functional coverage for chip_ns16550_com to quantify verification completeness
//    - Define coverpoints for register access types, transaction directions, and other key scenarios
//  Test Flow:
//    1. Define a covergroup describing the register/transaction combinations to cover
//    2. Call sample on each transaction from the write sampling function
//  Key Checkpoints:
//    - Coverage groups are sampled correctly as transactions occur
//    - Coverage data can be used to assess verification convergence
// ============================================================================

class uart_coverage extends uvm_subscriber #(isa_transaction);

    `uvm_component_utils(uart_coverage)

    // Functional coverage group cg_uart_access collecting design/verification coverage points.
    covergroup cg_uart_access;
        OFF: coverpoint item.addr[2:0] {
            bins rbr_thr_dll = {3'h0};
            bins ier_dlm     = {3'h1};
            bins iir_fcr     = {3'h2};
            bins lcr         = {3'h3};
            bins mcr         = {3'h4};
            bins lsr         = {3'h5};
            bins msr         = {3'h6};
            bins scr         = {3'h7};
        }
        RW: coverpoint item.read {
            bins read  = {1};
            bins write = {0};
        }
        OFF_X_RW: cross OFF, RW;
    endgroup

    isa_transaction item;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive cg_uart_access from new().
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_uart_access = new();
    endfunction

    // UVM analysis export callback: capture the observed transaction and update the reference model or coverage state.
    function void write(isa_transaction t);
        item = t;
        cg_uart_access.sample();
    endfunction

endclass
