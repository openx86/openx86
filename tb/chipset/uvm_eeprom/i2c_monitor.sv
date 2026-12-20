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
//  File        : i2c_monitor.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : I2C bus monitor
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: I2C bus monitor.
// ============================================================================

class i2c_monitor extends uvm_monitor;

    virtual i2c_if vif;
    uvm_analysis_port #(i2c_transaction) mon_ap;

    `uvm_component_utils(i2c_monitor)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_ap = new("mon_ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual i2c_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "i2c_if not set")
    endfunction

    task run_phase(uvm_phase phase);
        i2c_transaction tr;
        logic [ 7: 0] value;
        logic         scl_previous;
        logic         sda_previous;
        int unsigned  bit_index;
        int unsigned  byte_index;

        scl_previous = 1'b1;
        sda_previous = 1'b1;
        wait (vif.rst_n);
        forever begin
            @(posedge vif.clk);
            if (vif.scl && scl_previous && vif.sda_in != sda_previous) begin
                if (tr != null && tr.rw == i2c_transaction::I2C_WRITE && tr.data_q.size() != 0)
                    mon_ap.write(tr);
                tr = null;
                if (!vif.sda_in) begin
                    tr         = i2c_transaction::type_id::create("tr");
                    bit_index  = 0;
                    byte_index = 0;
                    value      = 8'd0;
                end
            end else if (tr != null && vif.scl && !scl_previous) begin
                if (bit_index == 8) begin
                    bit_index = 0;
                    byte_index++;
                end else begin
                    value = {value[ 6: 0], vif.sda_in};
                    bit_index++;
                    if (bit_index == 8) begin
                        if (byte_index == 0) begin
                            tr.dev_addr = value[ 7: 1];
                            tr.rw       = value[0] ? i2c_transaction::I2C_READ : i2c_transaction::I2C_WRITE;
                        end else if (tr.rw == i2c_transaction::I2C_WRITE) begin
                            case (byte_index)
                                1:       tr.word_addr[15: 8] = value;
                                2:       tr.word_addr[ 7: 0] = value;
                                default: tr.data_q.push_back(value);
                            endcase
                        end
                    end
                end
            end
            scl_previous = vif.scl;
            sda_previous = vif.sda_in;
        end
    endtask

endclass
