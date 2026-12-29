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
//  File       : is61wv102416_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:44 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the IS61WV102416 asynchronous SRAM model
//  checking byte enables, chip select and write behavior.
// ----------------------------------------------------------------------------
//  Description:
//  Asynchronous SRAM byte enable and chip select regression
// ============================================================================

`include "devices_model/sram/is61wv102416_model.svh"
module is61wv102416_model_tb;

    logic [19: 0] addr;
    logic [15: 0] data_in, data_out;
    logic [ 1: 0] data_oe;
    logic ce_n, oe_n, we_n, lb_n, ub_n, clk, rst_n;

    is61wv102416_model dut (
        .i_addr    (addr),
        .i_data    (data_in),
        .i_ce_n    (ce_n),
        .i_oe_n    (oe_n),
        .i_we_n    (we_n),
        .i_lb_n    (lb_n),
        .i_ub_n    (ub_n),
        .o_data    (data_out),
        .o_data_oe (data_oe),
        .clk       (clk),
        .rst_n     (rst_n)
    );

    initial begin
        clk     = 1'b0;
        rst_n   = 1'b1;
        addr    = 20'h12345;
        data_in = 16'h1234;
        ce_n    = 1'b1;
        oe_n    = 1'b1;
        we_n    = 1'b1;
        lb_n    = 1'b0;
        ub_n    = 1'b0;
        #10;
        ce_n = 1'b0;
        we_n = 1'b0;
        #10;
        we_n = 1'b1;
        #10;
        oe_n = 1'b0;
        #10;
        if (data_out !== 16'h1234 || data_oe !== 2'b11)
            $fatal(1, "SRAM full word read failed");
        oe_n    = 1'b1;
        data_in = 16'habcd;
        ub_n    = 1'b1;
        we_n    = 1'b0;
        #10;
        ce_n = 1'b1;
        #10;
        we_n = 1'b1;
        #10;
        ce_n = 1'b0;
        oe_n = 1'b0;
        ub_n = 1'b0;
        #10;
        if (data_out !== 16'h12cd || data_oe !== 2'b11)
            $fatal(1, "SRAM lower byte write failed");
        oe_n    = 1'b1;
        data_in = 16'h5678;
        lb_n    = 1'b1;
        we_n    = 1'b0;
        #10;
        we_n = 1'b1;
        #10;
        oe_n = 1'b0;
        lb_n = 1'b0;
        #10;
        if (data_out !== 16'h56cd || data_oe !== 2'b11)
            $fatal(1, "SRAM upper byte write failed");
        lb_n = 1'b1;
        #10;
        if (data_oe !== 2'b10)
            $fatal(1, "SRAM byte output enable failed");
        ce_n = 1'b1;
        #10;
        if (data_oe !== 2'b00)
            $fatal(1, "SRAM chip deselect failed");
        oe_n    = 1'b1;
        lb_n    = 1'b0;
        data_in = 16'hffff;
        we_n    = 1'b0;
        #10;
        we_n = 1'b1;
        #10;
        ce_n = 1'b0;
        oe_n = 1'b0;
        #10;
        if (data_out !== 16'h56cd)
            $fatal(1, "Deselected SRAM accepted a write");
        oe_n = 1'b1;
        data_in = 16'h1357;
        #10;
        we_n = 1'b0;
        #10;
        lb_n = 1'b1;
        #10;
        ub_n = 1'b1;
        #10;
        we_n = 1'b1;
        lb_n = 1'b0;
        ub_n = 1'b0;
        oe_n = 1'b0;
        #10;
        if (data_out !== 16'h1357)
            $fatal(1, "Byte-enable terminated SRAM writes failed");
        if ($test$plusargs("TEST_BAD_WRITE_PULSE")) begin
            oe_n = 1'b1;
            #10 we_n = 1'b0;
            #4 we_n = 1'b1;
            #10;
            $fatal(1, "SRAM write timing violation was not detected");
        end
        $display("PASS is61wv102416_model_tb");
        $finish;
    end

endmodule
