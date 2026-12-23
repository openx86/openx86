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
//  File        : pit_scoreboard.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Register-level scoreboard for chip_8254_pit
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: Register-level scoreboard for chip_8254_pit.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_8254_pit and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class pit_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(pit_scoreboard)

    uvm_analysis_imp #(isa_transaction, pit_scoreboard) mon_export;

    // per-counter state
    typedef struct {
        bit [15:0] reload;
        bit [15:0] count;
        bit [15:0] latched;
        bit [ 2:0] mode;
        bit [ 1:0] rw_fmt;
        bit        bcd_en;
        bit        write_wait_msb;
        bit        load_pending;
        bit        run_en;
        bit        out_r;
        bit        latch_valid;
        bit        read_msb_phase;
    } counter_state_t;

    counter_state_t cnt[0:2];

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_export from new("mon_export", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    // Reset the three PIT channel models to their architectural defaults.
    // Operation:
    //   - Iterate over int i = 0; i < 3; i++ to apply/check each directed vector or index.
    //   - Drive cnt[i].count from 16'd65536.
    //   - Drive cnt[i].latched from 16'd0.
    //   - Drive cnt[i].mode from 3'd3.
    //   - Drive cnt[i].rw_fmt from 2'b11.
    //   - Drive the stimulus/control signals cnt[i].bcd_en, cnt[i].write_wait_msb, cnt[i].load_pending, cnt[i].run_en, cnt[i].out_r, cnt[i].latch_valid, cnt[i].read_msb_phase to their programmed values.
    function void reset();

        // For block: Iterate over int i = 0; i < 3; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 3; i++) begin
            cnt[i].reload          = 16'd65536;
            cnt[i].count           = 16'd65536;
            cnt[i].latched         = 16'd0;
            cnt[i].mode            = 3'd3;
            cnt[i].rw_fmt          = 2'b11;
            cnt[i].bcd_en          = 1'b0;
            cnt[i].write_wait_msb  = 1'b1;
            cnt[i].load_pending    = 1'b0;
            cnt[i].run_en          = 1'b0;
            cnt[i].out_r           = 1'b1;
            cnt[i].latch_valid     = 1'b0;
            cnt[i].read_msb_phase  = 1'b0;
        end
    endfunction

    // Update the PIT channel model and check counter readback against it.
    // Operation:
    //   - Evaluate tr.read and drive the corresponding conditional behavior.
    //   - Evaluate cnt[ch].latch_valid and drive the corresponding conditional behavior.
    //   - Decode cnt[ch].rw_fmt to select the corresponding register/operation path.
    //   - Report a UVM fatal/error when a required configuration or check is not met.
    //   - Evaluate tr.data[5:4] == 2'b00 and drive the corresponding conditional behavior.
    //   - Drive cnt[ch].latched from cnt[ch].count.
    //   - Drive cnt[ch].rw_fmt from tr.data[5:4].
    //   - Drive cnt[ch].bcd_en from tr.data[0].
    //   - Drive cnt[ch].write_wait_msb from (tr.data[5:4] == 2'b11).
    //   - Drive the stimulus/control signals cnt[ch].load_pending, cnt[ch].run_en, cnt[ch].latch_valid, cnt[ch].read_msb_phase to their programmed values.
    function void write(isa_transaction tr);
        if (tr.read) begin
            if (tr.addr[1:0] != 2'b11) begin
                int ch = tr.addr[1:0];
                bit [15:0] rval;
                bit [ 7:0] expected;

                if (cnt[ch].latch_valid)
                    rval = cnt[ch].latched;
                else
                    rval = cnt[ch].count;

                unique case (cnt[ch].rw_fmt)
                    2'b01: expected = rval[7:0];
                    2'b10: expected = rval[15:8];
                    2'b11: expected = cnt[ch].read_msb_phase ? rval[15:8] : rval[7:0];
                    default: expected = rval[7:0];
                endcase

                if (tr.data !== expected)
                    `uvm_error("PIT_MISMATCH",
                        $sformatf("read cnt%0d addr=%04h exp=%02h got=%02h (count=%04h latched=%04h fmt=%b msb=%b)",
                            ch, tr.addr, expected, tr.data, rval, cnt[ch].latched,
                            cnt[ch].rw_fmt, cnt[ch].read_msb_phase))
            end
        end else begin
            if (tr.addr[1:0] == 2'b11) begin
                // control word
                if (tr.data[7:6] != 2'b11) begin
                    int ch = tr.data[7:6];
                    if (tr.data[5:4] == 2'b00) begin
                        // latch command
                        cnt[ch].latch_valid    = 1'b1;
                        cnt[ch].latched        = cnt[ch].count;
                        cnt[ch].read_msb_phase = 1'b0;
                    end else begin
                        cnt[ch].mode           = {1'b0, tr.data[3:1]};
                        cnt[ch].rw_fmt         = tr.data[5:4];
                        cnt[ch].bcd_en         = tr.data[0];
                        cnt[ch].write_wait_msb = (tr.data[5:4] == 2'b11);
                        cnt[ch].load_pending   = 1'b0;
                        cnt[ch].run_en         = 1'b0;
                        cnt[ch].latch_valid    = 1'b0;
                        cnt[ch].read_msb_phase = 1'b0;
                        cnt[ch].out_r          = (tr.data[3:1] == 3'b000) ? 1'b0 : 1'b1;
                    end
                end
            end else begin
                int ch = tr.addr[1:0];
                unique case (cnt[ch].rw_fmt)
                    2'b01: begin
                        cnt[ch].reload     = {8'h00, tr.data};
                        cnt[ch].load_pending = 1'b1;
                        cnt[ch].run_en     = 1'b1;
                        cnt[ch].write_wait_msb = 1'b1;
                        cnt[ch].latch_valid = 1'b0;
                        cnt[ch].read_msb_phase = 1'b0;
                    end
                    2'b10: begin
                        cnt[ch].reload     = {tr.data, 8'h00};
                        cnt[ch].load_pending = 1'b1;
                        cnt[ch].run_en     = 1'b1;
                        cnt[ch].write_wait_msb = 1'b1;
                        cnt[ch].latch_valid = 1'b0;
                        cnt[ch].read_msb_phase = 1'b0;
                    end
                    2'b11: begin
                        if (cnt[ch].write_wait_msb) begin
                            cnt[ch].write_wait_msb = 1'b0;
                            cnt[ch].latch_valid    = 1'b0;
                            cnt[ch].read_msb_phase = 1'b0;
                        end else begin
                            cnt[ch].reload         = {tr.data, cnt[ch].reload[15:8]};
                            cnt[ch].load_pending   = 1'b1;
                            cnt[ch].run_en         = 1'b1;
                            cnt[ch].write_wait_msb = 1'b1;
                            cnt[ch].latch_valid    = 1'b0;
                            cnt[ch].read_msb_phase = 1'b0;
                        end
                    end
                endcase
            end
        end
    endfunction

endclass
