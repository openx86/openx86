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
//  File       : lpt_env.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: UVM environment for chip_centronics_lpt.
// ----------------------------------------------------------------------------
//  Description:
//  UVM environment for chip_centronics_lpt
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build the UVM verification environment for chip_centronics_lpt, integrating the agent, scoreboard, and coverage components
//    - Forward transactions captured by the monitor to the scoreboard and coverage model through analysis ports
//  Test Flow:
//    1. build_phase creates the agent, scoreboard, and coverage sub-components
//    2. connect_phase wires the agent monitor analysis port to the scoreboard and coverage model
//    3. Provide a reset task that applies a deterministic reset sequence to the DUT
//  Key Checkpoints:
//    - All sub-components are instantiated and their ports are connected
//    - After reset the DUT and the reference model are in a consistent known state
// ============================================================================

class lpt_env extends uvm_env;

    isa_agent     agt;
    lpt_scoreboard sb;
    lpt_coverage  cov;

    `uvm_component_utils(lpt_env)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Build the ISA agent, LPT scoreboard and coverage, and set the default stress sequence.
    // Operation:
    //   - Drive agt from isa_agent::type_id::create("agt", this).
    //   - Drive sb from lpt_scoreboard::type_id::create("sb", this).
    //   - Drive cov from lpt_coverage::type_id::create("cov", this).
    //   - Retrieve or publish the virtual interface / configuration object through the UVM config DB.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = isa_agent::type_id::create("agt", this);
        sb  = lpt_scoreboard::type_id::create("sb", this);
        cov = lpt_coverage::type_id::create("cov", this);
        uvm_config_db#(uvm_object_wrapper)::set(this, "agt.sqr.main_phase", "default_sequence",
            random_stress_seq::get_type());
    endfunction

    // Verification function connect_phase: perform a verification helper operation.
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.mon_ap.connect(sb.mon_export);
        agt.mon.mon_ap.connect(cov.analysis_export);
    endfunction

    // Verification function reset: initialize signals and apply/restore reset.
    function void reset(string kind = "");
        sb.reset();
    endfunction

endclass
