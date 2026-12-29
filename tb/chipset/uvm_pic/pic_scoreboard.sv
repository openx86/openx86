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
//  File       : pic_scoreboard.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Reference model and scoreboard for
//  chip_8259_pic.
// ----------------------------------------------------------------------------
//  Description:
//  Reference model and scoreboard for chip_8259_pic
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_8259_pic and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class pic_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(pic_scoreboard)

    uvm_analysis_imp #(isa_transaction, pic_scoreboard) mon_export;

    // PIC state
    typedef enum logic [2:0] {
        ST_RESET, ST_ICW2, ST_ICW3, ST_ICW4, ST_READY
    } pic_state_e;

    pic_state_e state;
    bit         need_icw3;
    bit         need_icw4;
    bit         ltim;
    bit         aeoi;
    bit         read_isr;
    bit [ 7:0] icw2_vec;
    bit [ 7:0] imr;
    bit [ 7:0] irr;
    bit [ 7:0] isr;
    bit [ 7:0] ir_prev;

    // external inputs
    bit [ 7:0] ir_driven;

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_export from new("mon_export", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    // Reset the PIC reference model to its post-init state.
    // Operation:
    //   - Drive the stimulus/control signals state, need_icw3, need_icw4, ltim, aeoi, read_isr to their programmed values.
    //   - Drive icw2_vec from 8'h00.
    //   - Drive imr from 8'hFF.
    //   - Drive irr from 8'h00.
    //   - Drive isr from 8'h00.
    //   - Drive ir_prev from 8'h00.
    //   - Drive ir_driven from 8'h00.
    function void reset();
        state     = ST_RESET;
        need_icw3 = 1'b0;
        need_icw4 = 1'b0;
        ltim      = 1'b0;
        aeoi      = 1'b0;
        read_isr  = 1'b0;
        icw2_vec  = 8'h00;
        imr       = 8'hFF;
        irr       = 8'h00;
        isr       = 8'h00;
        ir_prev   = 8'h00;
        ir_driven = 8'h00;
    endfunction

    // highest priority index finder.
    // Operation:
    //   - Iterate over int i = 0; i < 8; i++ to apply/check each directed vector or index.
    function logic [2:0] highest_prio(logic [7:0] vec);

        // For block: Iterate over int i = 0; i < 8; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 8; i++)
            if (vec[i]) return i[2:0];
        return 3'd0;
    endfunction

    // Track ICW/OCW programming and verify IRR/ISR/IMR readback.
    // Operation:
    //   - Evaluate tr.read and drive the corresponding conditional behavior.
    //   - Evaluate tr.addr[0] == 1'b0 and drive the corresponding conditional behavior.
    //   - Evaluate tr.data !== expected and drive the corresponding conditional behavior.
    //   - Drive need_icw4 from tr.data[0].
    //   - Drive ltim from tr.data[3].
    //   - Drive icw2_vec from 8'h00.
    //   - Drive imr from 8'h00.
    //   - Drive irr from 8'h00.
    //   - Drive isr from 8'h00.
    //   - Drive state from need_icw3 ? ST_ICW3 : (need_icw4 ? ST_ICW4 : ST_READY).
    function void write(isa_transaction tr);
        if (tr.read) begin
            bit [7:0] expected;
            if (tr.addr[0] == 1'b0)
                expected = read_isr ? isr : irr;
            else
                expected = imr;
            if (tr.data !== expected)
                `uvm_error("PIC_MISMATCH",
                    $sformatf("read addr=%04h exp=%02h got=%02h (state=%s isr=%02h irr=%02h imr=%02h)",
                        tr.addr, expected, tr.data, state.name(), isr, irr, imr))
        end else begin
            if (tr.addr[0] == 1'b0) begin
                // command port
                if (tr.data[4]) begin
                    // ICW1
                    need_icw3 = ~tr.data[1];
                    need_icw4 = tr.data[0];
                    ltim      = tr.data[3];
                    aeoi      = 1'b0;
                    read_isr  = 1'b0;
                    icw2_vec  = 8'h00;
                    imr       = 8'h00;
                    irr       = 8'h00;
                    isr       = 8'h00;
                    ir_prev   = ir_driven;
                    state     = ST_ICW2;
                end else if (state == ST_READY) begin
                    if (tr.data[3]) begin
                        // OCW3
                        if (tr.data[1]) read_isr = tr.data[0];
                    end else begin
                        // OCW2 - EOI
                        if (tr.data[5]) begin
                            if (tr.data[6])
                                isr[tr.data[2:0]] = 1'b0;
                            else if (|isr)
                                isr[highest_prio(isr)] = 1'b0;
                        end
                    end
                end
            end else begin

                // Case block: Decode state and select the corresponding branch/operation.
                case (state)
                    ST_RESET: ;
                    ST_ICW2: begin
                        icw2_vec = tr.data;
                        state = need_icw3 ? ST_ICW3 : (need_icw4 ? ST_ICW4 : ST_READY);
                    end
                    ST_ICW3: begin
                        state = need_icw4 ? ST_ICW4 : ST_READY;
                    end
                    ST_ICW4: begin
                        aeoi  = tr.data[1];
                        state = ST_READY;
                    end
                    ST_READY: begin
                        imr = tr.data;
                    end
                endcase
            end
        end
    endfunction

    // update IR lines and check intr output.
    // Operation:
    //   - Evaluate ltim and drive the corresponding conditional behavior.
    //   - Drive masked from irr & ~imr.
    //   - Drive pending_valid from |masked.
    //   - Drive pending_idx from highest_prio(masked).
    //   - Drive isr_valid from |isr.
    //   - Drive isr_idx from highest_prio(isr).
    //   - Drive intr_expected from (state == ST_READY) && pending_valid && (!isr_valid || (pending_idx < isr_idx)).
    //   - Evaluate intr_expected and drive the corresponding conditional behavior.
    //   - Evaluate !aeoi and drive the corresponding conditional behavior.
    //   - Report a UVM fatal/error when a required configuration or check is not met.
    function void update_ir(logic [7:0] ir, logic intr_actual);
        logic [7:0] masked;
        logic       pending_valid;
        logic [2:0] pending_idx;
        logic       isr_valid;
        logic [2:0] isr_idx;
        logic       intr_expected;

        if (ltim)
            irr = ir;
        else
            irr = irr | ((~ir_prev) & ir);
        ir_prev = ir;
        ir_driven = ir;

        masked        = irr & ~imr;
        pending_valid = |masked;
        pending_idx   = highest_prio(masked);
        isr_valid     = |isr;
        isr_idx       = highest_prio(isr);

        intr_expected = (state == ST_READY) && pending_valid && (!isr_valid || (pending_idx < isr_idx));

        if (intr_expected) begin
            irr[pending_idx] = 1'b0;
            if (!aeoi) isr[pending_idx] = 1'b1;
        end

        if (intr_actual !== intr_expected)
            `uvm_error("PIC_INTR",
                $sformatf("o_intr mismatch: exp=%b got=%b (irr=%02h isr=%02h imr=%02h)",
                    intr_expected, intr_actual, irr, isr, imr))
    endfunction

endclass
