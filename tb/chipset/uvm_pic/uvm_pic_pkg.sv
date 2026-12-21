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
//  File        : uvm_pic_pkg.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : UVM package for chip_8259_pic
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: UVM package for chip_8259_pic.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Centralize the packages and files required by the chip_8259_pic UVM platform
//    - Import uvm_pkg and include components in dependency order
//  Test Flow:
//    1. import uvm_pkg and the relevant common/device packages
//    2. Include source files in interface, transaction, component, then test order
//  Key Checkpoints:
//    - Package types are visible to the top level
//    - Include order satisfies compilation dependencies
// ============================================================================

package uvm_pic_pkg;

    import uvm_pkg::*;
    import uvm_chipset_pkg::*;
    `include "uvm_macros.svh"

    `include "pic_scoreboard.sv"
    `include "pic_coverage.sv"
    `include "pic_env.sv"
    `include "pic_test_base.sv"
    `include "pic_test_smoke.sv"

endpackage
