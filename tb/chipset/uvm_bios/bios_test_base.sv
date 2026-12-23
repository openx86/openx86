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
//  File        : bios_test_base.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Base test for chip_pc_bios_eeprom
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Base test for chip_pc_bios_eeprom.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Provide a common base test for all chip_pc_bios_eeprom UVM tests
//    - Unify environment construction, topology printing, and end-of-test error accounting
//  Test Flow:
//    1. build_phase creates the env and passes the virtual interface through the config DB
//    2. end_of_elaboration_phase prints the verification platform topology
//    3. report_phase summarizes the UVM error count and decides the test result
//  Key Checkpoints:
//    - The env and virtual interface are configured correctly
//    - report_phase declares a pass when no UVM errors are reported
// ============================================================================

class bios_test_base extends uvm_test;

    bios_env env;
    virtual bios_if vif;

    `uvm_component_utils(bios_test_base)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Build the BIOS env and retrieve the virtual interface from the config DB.
    // Operation:
    //   - Drive env from bios_env::type_id::create("env", this).
    //   - Evaluate !uvm_config_db#(virtual bios_if)::get(this, "", "vif", vif) and drive the corresponding conditional behavior.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = bios_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual bios_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "bios_if not set")
    endfunction

    // Verification function end_of_elaboration_phase: perform a verification helper operation.
    function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction

    // Report TEST PASSED/FAILED based on the UVM error count.
    // Operation:
    //   - Drive svr from uvm_report_server::get_server().
    //   - Emit a diagnostic/progress message (RESULT).
    function void report_phase(uvm_phase phase);
        uvm_report_server svr;
        svr = uvm_report_server::get_server();
        if (svr.get_severity_count(UVM_ERROR) == 0)
            `uvm_info("RESULT", "*** TEST PASSED ***", UVM_LOW)
        else
            `uvm_info("RESULT", "*** TEST FAILED ***", UVM_LOW)
    endfunction

endclass
