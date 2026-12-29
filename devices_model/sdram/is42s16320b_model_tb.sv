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
//  File       : is42s16320b_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the IS42S16320B SDRAM model covering
//  initialization, bursts, DQM masks and bank isolation.
// ----------------------------------------------------------------------------
//  Description:
//  SDRAM initialization, burst, mask and bank isolation checks
// ============================================================================

`include "devices_model/sdram/is42s16320b_model.svh"
module is42s16320b_model_tb;

    logic clk, rst_n, cke, cs_n, ras_n, cas_n, we_n, dq_in_oe;
    logic [12: 0] addr;
    logic [ 1: 0] ba, dqm, dq_out_oe;
    logic [15: 0] dq_in, dq_out;

    is42s16320b_model #(
        .P_TRCD (2),
        .P_TRP  (2),
        .P_TRAS (3),
        .P_TRC  (3),
        .P_TRFC (3),
        .P_TWR  (1),
        .P_TMRD (2)
    ) dut (
        .i_addr  (addr),
        .i_ba    (ba),
        .i_cke   (cke),
        .i_cs_n  (cs_n),
        .i_ras_n (ras_n),
        .i_cas_n (cas_n),
        .i_we_n  (we_n),
        .i_dqm   (dqm),
        .i_dq    (dq_in),
        .i_dq_oe (dq_in_oe),
        .o_dq    (dq_out),
        .o_dq_oe (dq_out_oe),
        .clk     (clk),
        .rst_n   (rst_n)
    );

    always #10 clk = ~clk;

    task automatic command(
        input  logic [2: 0]  pins,
        input  logic [1: 0]  bank,
        input  logic [12: 0] address,
        input  logic [1: 0]  mask,
        input  logic [15: 0] data,
        input  logic         drive
    );
        @(negedge clk);
        {ras_n, cas_n, we_n} = pins;
        ba       = bank;
        addr     = address;
        dqm      = mask;
        dq_in    = data;
        dq_in_oe = drive;
        @(posedge clk);
        #1;
    endtask

    task automatic nop;
        command(3'b111, 2'b00, 13'h0000, 2'b00, 16'h0000, 1'b0);
    endtask

    initial begin
        clk      = 1'b0;
        rst_n    = 1'b0;
        cke      = 1'b1;
        cs_n     = 1'b0;
        ras_n    = 1'b1;
        cas_n    = 1'b1;
        we_n     = 1'b1;
        addr     = 13'h0000;
        ba       = 2'b00;
        dqm      = 2'b00;
        dq_in    = 16'h0000;
        dq_in_oe = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        command(3'b010, 2'b00, 13'h0400, 2'b00, 16'h0000, 1'b0);
        nop();
        repeat (8) begin
            command(3'b001, 2'b00, 13'h0000, 2'b00, 16'h0000, 1'b0);
            repeat (2) nop();
        end
        command(3'b000, 2'b00, 13'h0021, 2'b00, 16'h0000, 1'b0);
        nop();
        command(3'b011, 2'b01, 13'h0123, 2'b00, 16'h0000, 1'b0);
        nop();
        command(3'b100, 2'b01, 13'h0402, 2'b00, 16'h1234, 1'b1);
        command(3'b111, 2'b00, 13'h0000, 2'b10, 16'habcd, 1'b1);
        repeat (3) nop();
        command(3'b011, 2'b01, 13'h0123, 2'b00, 16'h0000, 1'b0);
        nop();
        command(3'b101, 2'b01, 13'h0402, 2'b00, 16'h0000, 1'b0);
        nop();
        if (dq_out_oe !== 2'b00)
            $fatal(1, "SDRAM read data appeared before CAS latency");
        nop();
        if (dq_out_oe !== 2'b11 || dq_out !== 16'h1234)
            $fatal(1, "SDRAM first burst read mismatch");
        nop();
        if (dq_out_oe !== 2'b11 || dq_out !== 16'h00cd)
            $fatal(1, "SDRAM byte-masked second burst read mismatch");
        nop();
        if (dq_out_oe !== 2'b00)
            $fatal(1, "SDRAM output remained enabled after burst");
        repeat (3) nop();
        command(3'b011, 2'b10, 13'h0123, 2'b00, 16'h0000, 1'b0);
        nop();
        command(3'b101, 2'b10, 13'h0402, 2'b00, 16'h0000, 1'b0);
        repeat (2) nop();
        if (dq_out !== 16'h0000)
            $fatal(1, "SDRAM bank isolation mismatch");
        nop();
        $display("PASS is42s16320b_model_tb");
        $finish;
    end

endmodule
