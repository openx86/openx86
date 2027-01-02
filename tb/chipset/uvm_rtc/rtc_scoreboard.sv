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
//  File       : rtc_scoreboard.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Register-level scoreboard for
//  chip_mc146818_rtc.
// ----------------------------------------------------------------------------
//  Description:
//  Register-level scoreboard for chip_mc146818_rtc
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_mc146818_rtc and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class rtc_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(rtc_scoreboard)

    uvm_analysis_imp #(isa_transaction, rtc_scoreboard) mon_export;

    bit [ 7:0] index_reg;
    bit [ 7:0] cmos_ram[0:127];

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_export from new("mon_export", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    // Reset the CMOS RAM model and restore register A, B, and century defaults.
    // Operation:
    //   - Drive index_reg from 8'h00.
    //   - Iterate over int i = 0; i < 128; i++ to apply/check each directed vector or index.
    //   - Drive cmos_ram[10] from 8'h26.
    function void reset();
        index_reg = 8'h00;

        // For block: Iterate over int i = 0; i < 128; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 128; i++)
            cmos_ram[i] = 8'h00;
        cmos_ram[10] = 8'h26;  // reg A default
        cmos_ram[11] = 8'h02;  // reg B default
        cmos_ram[50] = 8'h19;  // century default
    endfunction

    // Track index/data writes and verify CMOS register readback.
    // Operation:
    //   - Evaluate tr.read and drive the corresponding conditional behavior.
    //   - Decode idx to select the corresponding register/operation path.
    //   - Report a UVM fatal/error when a required configuration or check is not met.
    //   - Evaluate idx == 7'h0A and drive the corresponding conditional behavior.
    function void write(isa_transaction tr);
        if (tr.read) begin
            if (tr.addr[0] == 1'b0) begin
                // read index register
                if (tr.data !== index_reg)
                    `uvm_error("RTC_MISMATCH",
                        $sformatf("read index: exp=%02h got=%02h", index_reg, tr.data))
            end else begin
                bit [6:0] idx = index_reg[6:0];
                bit [7:0] expected;

                unique case (idx)
                    7'h0A: expected = {tr.data[7], cmos_ram[idx][6:0]};
                    7'h0C: begin
                        // The timer may set flags between bus transactions.
                        expected = {((tr.data[6] && cmos_ram[11][6]) ||
                                     (tr.data[5] && cmos_ram[11][5]) ||
                                     (tr.data[4] && cmos_ram[11][4])), tr.data[6:4], 4'b0000};
                    end
                    7'h0D  : expected = 8'h80;
                    default: expected = cmos_ram[idx];
                endcase

                if (tr.data !== expected)
                    `uvm_error("RTC_MISMATCH",
                        $sformatf("read idx=%02h: exp=%02h got=%02h", idx, expected, tr.data))
            end
        end else begin
            if (tr.addr[0] == 1'b0) begin
                // write index register
                index_reg = tr.data;
            end else begin
                bit [6:0] idx = index_reg[6:0];
                if (idx == 7'h0A)
                    cmos_ram[10] = tr.data & 8'h7F;
                else if (idx == 7'h0B)
                    cmos_ram[11] = tr.data;
                else if (idx == 7'h32)
                    cmos_ram[50] = tr.data;
                else if (idx != 7'h0C && idx != 7'h0D)
                    cmos_ram[idx] = tr.data;
            end
        end
    endfunction

endclass
