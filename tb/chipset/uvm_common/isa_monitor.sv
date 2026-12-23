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
//  File        : isa_monitor.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ISA bus monitor (captures read/write transactions)
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: ISA bus monitor (captures read/write
//  transactions).
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Passively sample read/write transactions on the ISA bus bus
//    - Publish captured transactions through an analysis port to the scoreboard/coverage model
//  Test Flow:
//    1. build_phase obtains the virtual interface
//    2. run_phase continuously monitors bus valid cycles and assembles transactions
//    3. Broadcast captured results through the analysis port
//  Key Checkpoints:
//    - Bus transactions are captured completely
//    - Analysis port output matches bus activity
// ============================================================================

class isa_monitor extends uvm_monitor;

    virtual isa_if vif;
    uvm_analysis_port #(isa_transaction) mon_ap;

    `uvm_component_utils(isa_monitor)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_ap from new("mon_ap", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_ap = new("mon_ap", this);
    endfunction

    // Verification function build_phase: perform a verification helper operation.
    // Operation:
    //   - Evaluate !uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif) and drive the corresponding conditional behavior.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "isa_if not set via uvm_config_db")
    endfunction

    // Sample bus activity on the monitor clocking block and publish ISA transactions.
    // Verification objectives:
    //   - Passively sample read/write transactions on the ISA bus bus
    //   - Publish captured transactions through an analysis port to the scoreboard/coverage model
    // Key checkpoints:
    //   - Bus transactions are captured completely
    //   - Analysis port output matches bus activity
    // Test sequence:
    //   - Evaluate vif.rst_n && !vif.mon_cb.cs_n && (!vif.mon_cb.rd_n || !vif.mon_cb.wr_n) and drive the corresponding conditional behavior.
    //   - Drive tr.addr from vif.mon_cb.addr.
    //   - Drive tr.read from !vif.mon_cb.rd_n.
    //   - Drive tr.data from tr.read ? vif.mon_cb.d_out : vif.mon_cb.d_in.
    task run_phase(uvm_phase phase);
        isa_transaction tr;
        forever begin
            @(vif.mon_cb);
            if (vif.rst_n && !vif.mon_cb.cs_n && (!vif.mon_cb.rd_n || !vif.mon_cb.wr_n)) begin
                tr      = isa_transaction::type_id::create("tr");
                tr.addr = vif.mon_cb.addr;
                tr.read = !vif.mon_cb.rd_n;
                tr.data = tr.read ? vif.mon_cb.d_out : vif.mon_cb.d_in;
                mon_ap.write(tr);
            end
        end
    endtask

endclass
