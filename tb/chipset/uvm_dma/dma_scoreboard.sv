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
//  File       : dma_scoreboard.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 16:58:04 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Scoreboard for chip_8237_dma.
// ----------------------------------------------------------------------------
//  Description:
//  Scoreboard for chip_8237_dma
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Build a reference model for chip_8237_dma and compare actual read data against expected values
//    - Maintain a shadow state of registers/memory as the oracle for transaction correctness
//  Test Flow:
//    1. reset restores the reference state to its reset value
//    2. write/expected_read entry points update the shadow state and return expected read data
//    3. Tests or the environment invoke the comparison entry point for transactions captured by the monitor
//  Key Checkpoints:
//    - The shadow state matches the DUT after each write
//    - No data mismatches occur across all compared transactions
// ============================================================================

class dma_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(dma_scoreboard)

    uvm_analysis_imp #(isa_transaction, dma_scoreboard) mon_export;

    // channel regs
    bit [15: 0] ch_addr [0: 3];
    bit [15: 0] ch_count[0: 3];

    // control regs
    bit [ 7: 0] reg_command;
    bit [ 3: 0] reg_request;
    bit [ 3: 0] reg_mask;
    bit [ 7: 0] reg_mode_last;
    bit [ 3: 0] reg_tc;
    bit         first_last;

    // page registers (0x80-0x8F)
    bit [ 7: 0] page_reg[0: 15];

    // DMA16 stub (0xC0-0xDF)
    bit [ 7: 0] dma16_stub[0: 31];

    // Component constructor: create the object and forward the instance name and parent to the base class.
    // Operation:
    //   - Drive mon_export from new("mon_export", this).
    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_export = new("mon_export", this);
    endfunction

    // Reset the DMA scoreboard model to its architectural reset values.
    // Operation:
    //   - Iterate over int i = 0; i < 4; i++ to apply/check each directed vector or index.
    //   - Drive ch_count[i] from 16'h0000.
    //   - Drive reg_request from 4'h0.
    //   - Drive reg_mask from 4'hF.
    //   - Drive reg_mode_last from 8'h00.
    //   - Drive reg_tc from 4'h0.
    //   - Iterate over int j = 0; j < 16; j++ to apply/check each directed vector or index.
    //   - Iterate over int k = 0; k < 32; k++ to apply/check each directed vector or index.
    function void reset();

        // For block: Iterate over int i = 0; i < 4; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 4; i++) begin
            ch_addr[i]  = 16'h0000;
            ch_count[i] = 16'h0000;
        end
        reg_command  = 8'h00;
        reg_request  = 4'h0;
        reg_mask     = 4'hF;
        reg_mode_last = 8'h00;
        reg_tc       = 4'h0;
        first_last   = 1'b0;

        // For block: Iterate over int j = 0; j < 16; j++ to apply and verify each directed vector or element.
        for (int j = 0; j < 16; j++) page_reg[j] = 8'h00;

        // For block: Iterate over int k = 0; k < 32; k++ to apply and verify each directed vector or element.
        for (int k = 0; k < 32; k++) dma16_stub[k] = 8'h00;
    endfunction

    // Update the DMA reference model for a transaction and check read data against it.
    // Operation:
    //   - When tr.read, execute the guarded control/verification logic.
    //   - Evaluate !first_last and drive the corresponding conditional behavior.
    //   - Drive ch_count[i] from 16'h0000.
    //   - Drive reg_request from 4'h0.
    //   - Drive reg_mask from 4'hF.
    //   - Drive reg_tc from 4'h0.
    function void write(isa_transaction tr);
        bit [15:0] a = tr.addr;

        if (tr.read) begin
            if (a <= 16'h000F) begin
                if (a[3:0] <= 4'h7) begin
                    int ch;
                    logic [15:0] value;
                    ch = int'(a[2:1]);
                    value = a[0] ? ch_count[ch] : ch_addr[ch];
                    check_read(tr, first_last ? value[15:8] : value[7:0], "CHANNEL");
                    first_last = ~first_last;
                end else begin
                    unique case (a[3:0])
                        4'h8: check_read(tr, {reg_request, reg_tc}, "STATUS");
                        4'h9: check_read(tr, 8'h00, "REQUEST");
                        4'hA: check_read(tr, {4'h0, reg_mask}, "MASK");
                        4'hB: check_read(tr, reg_mode_last, "MODE");
                        4'hF: check_read(tr, {4'h0, reg_mask}, "ALL_MASK");
                        default: check_read(tr, 8'hFF, "INVALID_LO");
                    endcase
                end
            end else if (a >= 16'h0080 && a <= 16'h008F) begin
                check_read(tr, page_reg[a[3:0]], "PAGE_REG");
            end else if (a >= 16'h00C0 && a <= 16'h00DF) begin
                check_read(tr, dma16_stub[a[4:0]], "DMA16");
            end else
                check_read(tr, 8'hFF, "NO_HIT");
        end else begin
            if (a <= 16'h000F) begin
                if (a[3:0] <= 4'h7) begin
                    int ch = a[2:1];
                    int is_count = a[0];
                    if (!first_last) begin
                        if (!is_count) ch_addr[ch][7:0]  = tr.data;
                        else           ch_count[ch][7:0] = tr.data;
                    end else begin
                        if (!is_count) ch_addr[ch][15:8] = tr.data;
                        else           ch_count[ch][15:8]= tr.data;
                    end
                    first_last = ~first_last;
                end else begin
                    unique case (a[3:0])
                        4'h8: reg_command               = tr.data;
                        4'h9: reg_request[tr.data[1:0]] = tr.data[2];
                        4'hA: reg_mask[tr.data[1:0]]    = tr.data[2];
                        4'hB: reg_mode_last             = tr.data;
                        4'hC: first_last                = 1'b0;
                        4'hD: begin

                            // For block: Iterate over int i = 0; i < 4; i++ to apply and verify each directed vector or element.
                            for (int i = 0; i < 4; i++) begin
                                ch_addr[i] = 16'h0000;
                                ch_count[i] = 16'h0000;
                            end
                            reg_command = 8'h00;
                            reg_mode_last = 8'h00;
                            reg_request = 4'h0;
                            reg_mask = 4'hF;
                            reg_tc = 4'h0;
                            first_last = 1'b0;
                        end
                        4'hE: reg_mask = 4'h0;
                        4'hF: reg_mask = tr.data[3:0];
                    endcase
                end
            end else if (a >= 16'h0080 && a <= 16'h008F) begin
                page_reg[a[3:0]] = tr.data;
            end else if (a >= 16'h00C0 && a <= 16'h00DF) begin
                dma16_stub[a[4:0]] = tr.data;
            end
        end
    endfunction

    // Verification function check_read: perform a verification helper operation.
    // Operation:
    //   - Evaluate tr.data !== expected and drive the corresponding conditional behavior.
    function void check_read(isa_transaction tr, bit [7:0] expected, string rgn);
        if (tr.data !== expected)
            `uvm_error("DMA_MISMATCH",
                $sformatf("read %s addr=%04h: exp=%02h got=%02h", rgn, tr.addr, expected, tr.data))
    endfunction

endclass
