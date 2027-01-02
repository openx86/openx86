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
//  File       : lpt_scoreboard.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-24 05:23:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Scoreboard for chip_centronics_lpt.
// ----------------------------------------------------------------------------
//  Description:
//  Scoreboard for chip_centronics_lpt
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_centronics_lpt and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class lpt_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(lpt_scoreboard)

    uvm_analysis_imp #(isa_transaction, lpt_scoreboard) mon_export;

    bit [ 7: 0] data_reg;
    bit [ 7: 0] ctrl_reg;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_export from new("mon_export", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    // Verification function reset: initialize signals and apply/restore reset.
    // Operation:
    //   - Drive data_reg from 8'h00.
    //   - Drive ctrl_reg from 8'h0C.
    function void reset();
        data_reg = 8'h00;
        ctrl_reg = 8'h0C;
    endfunction

    // Update the LPT model and check read data for the addressed register.
    // Operation:
    //   - When tr.read, execute the guarded control/verification logic.
    function void write(isa_transaction tr);
        if (tr.read) begin

            // Case block: Decode tr.addr[2:0] and select the corresponding branch/operation.
            case (tr.addr[2:0])
                3'h0: check_read(tr, data_reg, "DATA");
                3'h1: check_read(tr, 8'h7B, "STATUS");
                3'h2: check_read(tr, ctrl_reg, "CTRL");
                default: check_read(tr, 8'hFF, "INVALID");
            endcase
        end else begin

            // Case block: Decode tr.addr[2:0] and select the corresponding branch/operation.
            case (tr.addr[2:0])
                3'h0   : data_reg = tr.data;
                3'h2   : ctrl_reg = tr.data;
                default: ;
            endcase
        end
    endfunction

    // Compare an LPT read against the model and report a mismatch.
    // Operation:
    //   - Evaluate tr.data !== expected and drive the corresponding conditional behavior.
    function void check_read(isa_transaction tr, bit [7:0] expected, string regname);
        if (tr.data !== expected)
            `uvm_error("LPT_MISMATCH",
                $sformatf("read %s addr=%04h: exp=%02h got=%02h",
                    regname, tr.addr, expected, tr.data))
    endfunction

endclass
