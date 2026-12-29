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
//  File       : uvm_lpt_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-21 04:30:50 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: UVM package for chip_centronics_lpt.
// ----------------------------------------------------------------------------
//  Description:
//  UVM package for chip_centronics_lpt
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Centralize the packages and files required by the chip_centronics_lpt UVM platform
//    - Import uvm_pkg and include components in dependency order
//  Test Flow:
//    1. import uvm_pkg and the relevant common/device packages
//    2. Include source files in interface, transaction, component, then test order
//  Key Checkpoints:
//    - Package types are visible to the top level
//    - Include order satisfies compilation dependencies
// ============================================================================

package uvm_lpt_pkg;

    import uvm_pkg::*;
    import uvm_chipset_pkg::*;
    `include "uvm_macros.svh"

    `include "lpt_scoreboard.sv"
    `include "lpt_coverage.sv"
    `include "lpt_env.sv"
    `include "lpt_test_base.sv"
    `include "lpt_test_smoke.sv"
    `include "lpt_test_stress.sv"

endpackage
