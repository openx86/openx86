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
//  File       : lpt_test_base.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Base test for chip_centronics_lpt.
// ----------------------------------------------------------------------------
//  Description:
//  Base test for chip_centronics_lpt
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Provide a common base test for all chip_centronics_lpt UVM tests
//    - Unify environment construction, topology printing, and end-of-test error accounting
//  Test Flow:
//    1. build_phase creates the env and passes the virtual interface through the config DB
//    2. end_of_elaboration_phase prints the verification platform topology
//    3. report_phase summarizes the UVM error count and decides the test result
//  Key Checkpoints:
//    - The env and virtual interface are configured correctly
//    - report_phase declares a pass when no UVM errors are reported
// ============================================================================

class lpt_test_base extends uvm_test;

    lpt_env env;
    virtual isa_if vif;

    `uvm_component_utils(lpt_test_base)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Build the LPT env and retrieve the virtual interface from the config DB.
    // Operation:
    //   - Drive env from lpt_env::type_id::create("env", this).
    //   - Evaluate !uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif) and drive the corresponding conditional behavior.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = lpt_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual isa_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "isa_if not set via uvm_config_db")
        end
        uvm_config_db#(virtual isa_if)::set(this, "env.agt.*", "vif", vif);
    endfunction

    // Verification function end_of_elaboration_phase: perform a verification helper operation.
    function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction

    // Raise an objection, reset the environment, wait for release, then drop the objection.
    // Verification objectives:
    //   - Provide a common base test for all chip_centronics_lpt UVM tests
    //   - Unify environment construction, topology printing, and end-of-test error accounting
    // Key checkpoints:
    //   - The env and virtual interface are configured correctly
    //   - report_phase declares a pass when no UVM errors are reported
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n === 1'b1 becomes true.
    //   - Wait for 10 posedge vif.clk events before proceeding.
    //   - Drop the UVM phase objection so the current phase can complete.
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        env.reset();
        wait (vif.rst_n === 1'b1);
        repeat (10) @(posedge vif.clk);
        phase.drop_objection(this);
    endtask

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
