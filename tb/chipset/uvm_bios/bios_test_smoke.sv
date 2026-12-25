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
    bit window_select;
    bit [1:0] region;
    covergroup cg_bios_windows;
        WINDOW: coverpoint window_select;
        REGION: coverpoint region;
        WINDOW_X_REGION: cross WINDOW, REGION;
    endgroup

    `uvm_component_utils(bios_smoke_test)

    // Component constructor: create the object and forward the instance name and parent to the base class.
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_bios_windows = new();
    endfunction

    task check_window(input bit ext_window, input logic [16: 0] offset);
        logic [31: 0] data;
        vif.read_window(ext_window, offset, data);
        if (data !== env.sb.expected_read(offset))
            `uvm_error("BIOS_READ", $sformatf("window=%b offset=%05h data=%08h", ext_window, offset, data))
        window_select = ext_window;
        if (offset == 17'h00000) region = 2'd0;
        else if (offset == 17'h1FFFC) region = 2'd1;
        else if (offset == 17'h1FFFE) region = 2'd2;
        else region = 2'd3;
        cg_bios_windows.sample();
    endtask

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

        // Write the complete shadow before reading it through both windows.
        for (int word_idx = 0; word_idx < 32768; word_idx++) begin
            logic [16: 0] offset;
            logic [31: 0] data;
            offset = 17'(word_idx * 4);
            data = 32'hA5C3_0000 ^ 32'(word_idx * 4);
            vif.write_window(offset, data);
            env.sb.write_word(offset, data);
        end
        for (int word_idx = 0; word_idx < 32768; word_idx++) begin
            logic [16: 0] offset;
            logic [31: 0] data;
            offset = 17'(word_idx * 4);
            for (int win = 0; win < 2; win++) begin
                vif.read_window(1'(win), offset, data);
                if (data !== env.sb.expected_read(offset))
                    `uvm_error("BIOS_SHADOW", $sformatf("window=%0d offset=%05h data=%08h", win, offset, data))
            end
        end
        vif.write_window(17'h1FFFE, 32'hDEAD_BEEF);
        env.sb.write_word(17'h1FFFE, 32'hDEAD_BEEF);
        for (int win = 0; win < 2; win++) begin
            check_window(1'(win), 17'h00000);
            check_window(1'(win), 17'h10000);
            check_window(1'(win), 17'h1FFFC);
            check_window(1'(win), 17'h1FFFE);
        end
        `uvm_info("SMOKE", "BIOS smoke test done", UVM_LOW)
        phase.drop_objection(this);
    endtask

endclass
