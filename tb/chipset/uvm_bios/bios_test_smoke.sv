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
//  File        : bios_test_smoke.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Smoke test for chip_pc_bios_eeprom
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Smoke test for chip_pc_bios_eeprom.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Run a smoke test on chip_pc_bios_eeprom to verify the basic read/write datapath
//    - Covers both the sys and ext read windows and address wrap-around at the ROM tail
//  Test Flow:
//    1. run_phase raises an objection, calls env.reset, and waits for reset release
//    2. Issue a representative set of read/write transactions through the virtual interface
//    3. Compare readback data against scoreboard expectations and report each item
//  Key Checkpoints:
//    - All representative read/write transactions return correct data
//    - The test drops its objection and terminates normally
// ============================================================================

class bios_smoke_test extends bios_test_base;

    `uvm_component_utils(bios_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Smoke test: preload ROM patterns and verify reads at both window boundaries.
    // Verification objectives:
    //   - Run a smoke test on chip_pc_bios_eeprom to verify the basic read/write datapath
    //   - Covers both the sys and ext read windows and address wrap-around at the ROM tail
    // Key checkpoints:
    //   - All representative read/write transactions return correct data
    //   - The test drops its objection and terminates normally
    // Test sequence:
    //   - Raise a UVM phase objection to keep the test active while stimulus runs.
    //   - Block until vif.rst_n becomes true.
    //   - Emit a diagnostic/progress message (TEST).
    //   - Emit a diagnostic/progress message (SMOKE).
    task run_phase(uvm_phase phase);
        logic [31: 0] observed_data;

        phase.raise_objection(this);
        env.reset();

        // Match the ROM test pattern initialized by tb_bios_top.
        env.sb.preload(0, 8'h11);
        env.sb.preload(1, 8'h22);
        env.sb.preload(2, 8'h33);
        env.sb.preload(3, 8'h44);
        env.sb.preload(131068, 8'hAA);
        env.sb.preload(131069, 8'hBB);
        env.sb.preload(131070, 8'hCC);
        env.sb.preload(131071, 8'hDD);

        wait (vif.rst_n);

        // T1: sys window read @0
        `uvm_info("TEST", "T1: sys window @0", UVM_LOW)
        vif.read_window(1'b0, 17'h00000, observed_data);
        if (observed_data !== env.sb.expected_read(17'h00000))
            `uvm_error("SMOKE", $sformatf("sys @0 exp=44332211 got=%08h", observed_data))
        else
            `uvm_info("SMOKE", "sys @0: PASS", UVM_LOW)

        // T2: sys window @131068 (near wrap)
        `uvm_info("TEST", "T2: sys window @131068", UVM_LOW)
        vif.read_window(1'b0, 17'h1FFFC, observed_data);
        if (observed_data !== env.sb.expected_read(17'h1FFFC))
            `uvm_error("SMOKE", $sformatf("sys @131068 exp=DDCCBBAA got=%08h", observed_data))
        else
            `uvm_info("SMOKE", "sys @131068: PASS", UVM_LOW)

        // T3: ext window @0
        `uvm_info("TEST", "T3: ext window @0", UVM_LOW)
        vif.read_window(1'b1, 17'h00000, observed_data);
        if (observed_data !== env.sb.expected_read(17'h00000))
            `uvm_error("SMOKE", $sformatf("ext @0 exp=44332211 got=%08h", observed_data))
        else
            `uvm_info("SMOKE", "ext @0: PASS", UVM_LOW)

        // T4: ext window @131068 (near wrap)
        `uvm_info("TEST", "T4: ext window @131068", UVM_LOW)
        vif.read_window(1'b1, 17'h1FFFC, observed_data);
        if (observed_data !== env.sb.expected_read(17'h1FFFC))
            `uvm_error("SMOKE", $sformatf("ext @131068 exp=DDCCBBAA got=%08h", observed_data))
        else
            `uvm_info("SMOKE", "ext @131068: PASS", UVM_LOW)

        // T5: a dword at the end of the ROM wraps byte-by-byte.
        `uvm_info("TEST", "T5: sys window wrapping", UVM_LOW)
        vif.read_window(1'b0, 17'h1FFFE, observed_data);
        if (observed_data !== env.sb.expected_read(17'h1FFFE))
            `uvm_error("SMOKE", $sformatf("sys @wrap exp=2211DDCC got=%08h", observed_data))
        else
            `uvm_info("SMOKE", "sys @wrap: PASS", UVM_LOW)

        `uvm_info("SMOKE", "BIOS smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
