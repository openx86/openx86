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
//  File        : uart_test_base.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Base test for chip_ns16550_com
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Base test for chip_ns16550_com.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Provide a common base test for all chip_ns16550_com UVM tests
//    - Unify environment construction, topology printing, and end-of-test error accounting
//  Test Flow:
//    1. build_phase creates the env and passes the virtual interface through the config DB
//    2. end_of_elaboration_phase prints the verification platform topology
//    3. report_phase summarizes the UVM error count and decides the test result
//  Key Checkpoints:
//    - The env and virtual interface are configured correctly
//    - report_phase declares a pass when no UVM errors are reported
// ============================================================================

class uart_test_base extends uvm_test;

    uart_env env;
    virtual isa_if vif;

    `uvm_component_utils(uart_test_base)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Functional block: Build the UART env and retrieve the virtual interface from the config DB.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = uart_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "isa_if not set via uvm_config_db")
        uvm_config_db#(virtual isa_if)::set(this, "env.agt.*", "vif", vif);
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction

    // Functional block: Raise an objection, reset the environment, wait for release, then drop the objection.
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);
        phase.drop_objection(this);
    endtask

    // Functional block: Report TEST PASSED/FAILED based on the UVM error count.
    function void report_phase(uvm_phase phase);
        uvm_report_server svr;
        svr = uvm_report_server::get_server();
        if (svr.get_severity_count(UVM_ERROR) == 0)
            `uvm_info("RESULT", "*** TEST PASSED ***", UVM_LOW)
        else
            `uvm_info("RESULT", "*** TEST FAILED ***", UVM_LOW)
    endfunction

endclass
