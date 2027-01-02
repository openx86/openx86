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
//  File       : pit_scoreboard.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-24 05:23:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Register-level scoreboard for chip_8254_pit.
// ----------------------------------------------------------------------------
//  Description:
//  Register-level scoreboard for chip_8254_pit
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

    localparam time LP_CLOCK_PERIOD = 10ns; // Clock period constant
    typedef struct {
        int unsigned reload;
        logic [15: 0] latched;
        logic [ 2: 0] mode;
        logic [ 1: 0] format;
        bit bcd;
        bit next_high;
        bit read_high;
        bit latch_valid;
        bit running;
        time loaded_at;
    } counter_t;
    counter_t counters[3];

    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    function void reset();
        foreach (counters[ch]) begin
            counters[ch].reload = 65536;
            counters[ch].latched = 16'd0;
            counters[ch].mode = 3;
            counters[ch].format = 2'b11;
            counters[ch].bcd = 0;
            counters[ch].next_high = 0;
            counters[ch].read_high = 0;
            counters[ch].latch_valid = 0;
            counters[ch].running = (ch == 0);
            counters[ch].loaded_at = $time;
        end
    endfunction

    function automatic int unsigned decode_count(logic [15: 0] raw, bit bcd);
        int unsigned value;
        if (bcd) begin
            value = int'(raw[15:12]) * 1000 + int'(raw[11:8]) * 100 +
                    int'(raw[7:4]) * 10 + int'(raw[3:0]);
            return value == 0 ? 10000 : value;
        end
        return raw == 0 ? 65536 : int'(raw);
    endfunction

    function automatic logic [15: 0] current_count(int ch);
        longint unsigned elapsed;
        int unsigned value;
        elapsed = 0;
        if (counters[ch].running && $time > counters[ch].loaded_at)
            elapsed = (($time - counters[ch].loaded_at) / LP_CLOCK_PERIOD) - 1;
        if (counters[ch].mode == 2 || counters[ch].mode == 3)
            value = counters[ch].reload - int'(elapsed % counters[ch].reload);
        else
            value = elapsed >= counters[ch].reload ? 0 : counters[ch].reload - int'(elapsed);
        if (counters[ch].bcd)
            return {4'((value / 1000) % 10), 4'((value / 100) % 10),
                    4'((value / 10) % 10), 4'(value % 10)};
        return 16'(value);
    endfunction

    function void write(isa_transaction tr);
        int ch;
        logic [15: 0] value;
        logic [7: 0] expected;
        ch = int'(tr.addr[1:0]);
        if (tr.read) begin
            if (ch == 3)
                return;
            value = counters[ch].latch_valid ? counters[ch].latched : current_count(ch);
            case (counters[ch].format)
                2'b10  : expected = value[15:8];
                2'b11  : expected = counters[ch].read_high ? value[15:8] : value[7:0];
                default: expected = value[7:0];
            endcase
            if (tr.data !== expected)
                `uvm_error("PIT_MISMATCH", $sformatf("ch%0d expected=%02h got=%02h", ch, expected, tr.data))
            if (counters[ch].format == 2'b11 && !counters[ch].read_high)
                counters[ch].read_high = 1;
            else begin
                counters[ch].read_high = 0;
                counters[ch].latch_valid = 0;
            end
        end else if (ch == 3) begin
            ch = int'(tr.data[7:6]);
            if (ch == 3) begin
                for (int i = 0; i < 3; i++)
                    if (tr.data[i + 1]) begin
                        counters[i].latched = current_count(i);
                        counters[i].latch_valid = 1;
                        counters[i].read_high = 0;
                    end
            end else if (tr.data[5:4] == 0) begin
                counters[ch].latched = current_count(ch);
                counters[ch].latch_valid = 1;
                counters[ch].read_high = 0;
            end else begin
                counters[ch].format = tr.data[5:4];
                counters[ch].mode = tr.data[3:1] >= 6 ? tr.data[3:1] - 3'd4 : tr.data[3:1];
                counters[ch].bcd = tr.data[0];
                counters[ch].next_high = 0;
                counters[ch].read_high = 0;
                counters[ch].latch_valid = 0;
                counters[ch].running = 0;
            end
        end else begin
            if (counters[ch].format == 2'b11 && !counters[ch].next_high) begin
                counters[ch].latched[7:0] = tr.data;
                counters[ch].next_high = 1;
            end else begin
                case (counters[ch].format)
                    2'b10  : value = {tr.data, 8'h00};
                    2'b11  : value = {tr.data, counters[ch].latched[7:0]};
                    default: value = {8'h00, tr.data};
                endcase
                counters[ch].reload = decode_count(value, counters[ch].bcd);
                counters[ch].loaded_at = $time + LP_CLOCK_PERIOD;
                counters[ch].running = 1;
                counters[ch].next_high = 0;
                counters[ch].read_high = 0;
                counters[ch].latch_valid = 0;
            end
        end
    endfunction
endclass
