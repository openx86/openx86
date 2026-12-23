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
//  File        : rtc_coverage.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Functional coverage for chip_mc146818_rtc
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Functional coverage for chip_mc146818_rtc.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Collect functional coverage for chip_mc146818_rtc to quantify verification completeness
//    - Define coverpoints for register access types, transaction directions, and other key scenarios
//  Test Flow:
//    1. Define a covergroup describing the register/transaction combinations to cover
//    2. Call sample on each transaction from the write sampling function
//  Key Checkpoints:
//    - Coverage groups are sampled correctly as transactions occur
//    - Coverage data can be used to assess verification convergence
// ============================================================================

class rtc_coverage extends uvm_subscriber #(isa_transaction);

    `uvm_component_utils(rtc_coverage)

    // Functional coverage group cg_rtc_access collecting design/verification coverage points.
    covergroup cg_rtc_access;
        A0: coverpoint item.addr[0] {
            bins index = {0};
            bins data  = {1};
        }
        RW: coverpoint item.read {
            bins read  = {1};
            bins write = {0};
        }
    endgroup

    isa_transaction item;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive cg_rtc_access from new().
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_rtc_access = new();
    endfunction

    // UVM analysis export callback: capture the observed transaction and update the reference model or coverage state.
    function void write(isa_transaction t);
        item = t;
        cg_rtc_access.sample();
    endfunction

endclass
