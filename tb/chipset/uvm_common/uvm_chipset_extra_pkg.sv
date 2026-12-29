// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : uvm_chipset_extra_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: self-checking FDC, PCI and system port state
//  tests extending the chipset UVM agent environments.
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking UVM tests for FDC, PCI and system ports
// ============================================================================

package uvm_chipset_extra_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class fdc_state_test extends uvm_test;
        `uvm_component_utils(fdc_state_test)
        virtual isa_if vif;
        virtual fdc_media_if media;
        bit [7:0] opcode;
        bit [2:0] media_flags;
        covergroup cg_fdc_decode;
            OP: coverpoint opcode { bins opcodes[] = {[0:255]}; }
            MEDIA: coverpoint media_flags;
            OP_X_MEDIA: cross OP, MEDIA;
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            cg_fdc_decode = new();
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif) ||
                !uvm_config_db#(virtual fdc_media_if)::get(this, "", "media", media))
                `uvm_fatal("NOVIF", "FDC interfaces missing")
        endfunction

        task write_port(input logic [2:0] port_num, input logic [7:0] data);
            logic [7:0] unused_data;
            vif.transfer(16'(port_num), 1'b0, data, unused_data);
        endtask

        task check_port(input logic [2:0] port_num, input logic [7:0] expected);
            logic [7:0] data;
            vif.transfer(16'(port_num), 1'b1, 8'h00, data);
            if (data !== expected)
                `uvm_error("FDC_READ", $sformatf("opcode=%02h media=%b port=%0d expected=%02h got=%02h",
                           opcode, media_flags, port_num, expected, data))
        endtask

        task run_phase(uvm_phase phase);
            phase.raise_objection(this);
            wait (vif.rst_n);
            media.done  = 1'b0;
            media.error = 1'b0;
            for (int flags = 0; flags < 8; flags++)
                for (int op = 0; op < 256; op++) begin
                    int nparams;
                    logic [7:0] first_result;
                    bit has_result;
                    opcode = 8'(op);
                    media_flags = 3'(flags);
                    media.present  = media_flags[2];
                    media.ready    = media_flags[1];
                    media.writable = media_flags[0];
                    case (op & 31)
                        3, 15: nparams = 2;
                        4, 7, 10: nparams = 1;
                        5, 6: nparams = 8;
                        19: nparams = 3;
                        default: nparams = 0;
                    endcase
                    write_port(3'd2, 8'h00);
                    write_port(3'd2, 8'h1C);
                    write_port(3'd5, opcode);
                    for (int p = 0; p < nparams; p++)
                        write_port(3'd5, 8'h00);
                    repeat (4) @(negedge vif.clk);
                    has_result = 1'b1;
                    case (op & 31)
                        3, 7, 15, 19: begin has_result = 1'b0; first_result = 8'h00; end
                        4: first_result = {1'b0, !media.writable, media.present, 5'b11000};
                        5, 6: first_result = media.present ? 8'h40 : 8'h48;
                        8: first_result = 8'hC0;
                        10: first_result = media.present ? 8'h00 : 8'h48;
                        16: first_result = 8'h90;
                        default: first_result = 8'h80;
                    endcase
                    check_port(3'd4, has_result ? 8'hD0 : 8'h80);
                    if (has_result)
                        check_port(3'd5, first_result);
                    cg_fdc_decode.sample();
                end
            phase.drop_objection(this);
        endtask
    endclass

    class pci_state_test extends uvm_test;
        `uvm_component_utils(pci_state_test)
        virtual pci_cfg_if vif;
        bit bus_zero, device_zero, function_zero, enabled;
        covergroup cg_pci_decode;
            BUS: coverpoint bus_zero;
            DEV: coverpoint device_zero;
            FN: coverpoint function_zero;
            EN: coverpoint enabled;
            SELECT_CROSS: cross BUS, DEV, FN, EN;
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            cg_pci_decode = new();
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual pci_cfg_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "PCI interface missing")
        endfunction

        task run_phase(uvm_phase phase);
            logic [31:0] data, address;
            phase.raise_objection(this);
            wait (vif.rst_n);
            for (int en = 0; en < 2; en++)
                for (int bus = 0; bus < 256; bus++)
                    for (int dev = 0; dev < 32; dev++)
                        for (int fn = 0; fn < 8; fn++) begin
                            enabled = 1'(en);
                            bus_zero = bus == 0;
                            device_zero = dev == 0;
                            function_zero = fn == 0;
                            address = (32'(en) << 31) | (32'(bus) << 16) |
                                      (32'(dev) << 11) | (32'(fn) << 8);
                            vif.write_cfg(1'b0, address);
                            vif.read_cfg(1'b1, data);
                            if (data !== ((en && bus_zero && device_zero && function_zero) ?
                                          32'h1237_8086 : 32'hFFFF_FFFF))
                                `uvm_error("PCI_DECODE", $sformatf("address=%08h data=%08h", address, data))
                            cg_pci_decode.sample();
                        end
            for (int value = 0; value < 256; value++) begin
                vif.write_cfg(1'b0, 32'h8000_0058);
                vif.write_cfg(1'b1, {8'(value), 8'(value), 8'(value), 8'h00});
                vif.read_cfg(1'b1, data);
                if (data !== {8'(value), 8'(value), 8'(value), 8'h00})
                    `uvm_error("PCI_PAM", $sformatf("value=%02h data=%08h", 8'(value), data))
                vif.write_cfg(1'b0, 32'h8000_005C);
                vif.write_cfg(1'b1, {4{8'(value)}});
                vif.read_cfg(1'b1, data);
                if (data !== {4{8'(value)}})
                    `uvm_error("PCI_PAM", $sformatf("value=%02h data=%08h", 8'(value), data))
            end
            phase.drop_objection(this);
        endtask
    endclass

    class sysport_state_test extends uvm_test;
        `uvm_component_utils(sysport_state_test)
        virtual isa_if vif;
        virtual sysport_pins_if pins;
        bit [7:0] value;
        bit timer_level;
        covergroup cg_sysport;
            DATA: coverpoint value { bins values[] = {[0:255]}; }
            TIMER: coverpoint timer_level;
            DATA_X_TIMER: cross DATA, TIMER;
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            cg_sysport = new();
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif) ||
                !uvm_config_db#(virtual sysport_pins_if)::get(this, "", "pins", pins))
                `uvm_fatal("NOVIF", "System port interfaces missing")
        endfunction

        task run_phase(uvm_phase phase);
            logic [7:0] data;
            phase.raise_objection(this);
            wait (vif.rst_n);
            for (int val = 0; val < 256; val++)
                for (int timer = 0; timer < 2; timer++) begin
                    value = 8'(val);
                    timer_level = 1'(timer);
                    pins.timer_out = timer_level;
                    vif.transfer(16'h0092, 1'b0, value, data);
                    @(negedge vif.clk);
                    if ({pins.a20_en, pins.fast_reset} !== value[1:0])
                        `uvm_error("SYS92", $sformatf("value=%02h", value))
                    vif.transfer(16'h0092, 1'b1, 8'h00, data);
                    if (data !== {6'h00, value[1:0]})
                        `uvm_error("SYS92", $sformatf("value=%02h read=%02h", value, data))
                    vif.transfer(16'h0061, 1'b0, value, data);
                    @(negedge vif.clk);
                    if (pins.speaker !== (timer_level && value[1]))
                        `uvm_error("SPEAKER", $sformatf("value=%02h timer=%b", value, timer_level))
                    vif.transfer(16'h0061, 1'b1, 8'h00, data);
                    if ((data & 8'hCF) !== (value & 8'hCF) || data[5] !== timer_level)
                        `uvm_error("SYS61", $sformatf("value=%02h timer=%b read=%02h", value, timer_level, data))
                    cg_sysport.sample();
                end
            phase.drop_objection(this);
        endtask
    endclass
endpackage
