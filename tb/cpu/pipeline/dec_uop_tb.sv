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
//  File       : dec_uop_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify decode, conversion and queuing integration.
// ----------------------------------------------------------------------------
//  Description:
//  Checks NOP and MOV immediate, backpressure, EIP and flush.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module dec_uop_tb;
    logic                    clk;
    logic                    rst_n;
    logic [15: 0][7: 0]      instruction;
    logic                    instruction_valid;
    logic [5: 0]             count;
    logic [31: 0]            eip;
    logic                    dec_ready;
    logic                    dec_fire;
    logic [3: 0]             consume;
    logic                    dec_error;
    logic                    flush;
    logic                    valid;
    logic                    reg_ready;
    logic                    stall;
    micro_op_t               uop;

    dec_uop dut (
        .i_ifu_instruction       (instruction),
        .i_ifu_instruction_valid (instruction_valid),
        .i_ifu_segment_fault     (1'b0),
        .i_ifu_fifo_count        (count),
        .i_ifu_eip               (eip),
        .o_ifu_dec_ready         (dec_ready),
        .o_ifu_dec_fire          (dec_fire),
        .o_ifu_dec_consume_bytes (consume),
        .o_ifu_dec_error         (dec_error),
        .i_uop_flush             (flush),
        .o_uop_valid             (valid),
        .o_uop                   (uop),
        .i_reg_ready             (reg_ready),
        .i_stall                 (stall),
        .i_default_size_32       (1'b0),
        .clk                     (clk),
        .rst_n                   (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic issue(input logic [23: 0] bytes, input logic [3: 0] length);
        instruction       = '0;
        instruction[0]    = bytes[7: 0];
        instruction[1]    = bytes[15: 8];
        instruction[2]    = bytes[23:16];
        count             = {2'b00, length};
        instruction_valid = 1'b1;
        repeat (30) begin
            @(negedge clk);
            if (dec_fire)
                break;
        end
        if (!dec_fire || dec_error || consume != length)
            $fatal(1, "FAIL: invalid decoder fire/length");
        @(negedge clk);
        instruction_valid = 1'b0;
        count = '0;
    endtask

    task automatic consume_uop;
        reg_ready = 1'b1;
        @(negedge clk);
        reg_ready = 1'b0;
    endtask

    initial begin
        rst_n             = 1'b0;
        instruction       = '0;
        instruction_valid = 1'b0;
        count             = '0;
        eip               = 32'h1000;
        flush             = 1'b0;
        reg_ready         = 1'b0;
        stall             = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        issue(24'h000090, 4'd1);
        if (!valid || uop.uop_opcode !== `UOP_NOP || uop.uop_insn_eip !== 32'h1000)
            $fatal(1, "FAIL: NOP conversion");
        repeat (2) @(negedge clk);
        if (!valid || uop.uop_opcode !== `UOP_NOP)
            $fatal(1, "FAIL: queued uop changed while stalled");
        consume_uop();
        eip = 32'h1001;
        issue(24'h1234B8, 4'd3);
        if (!valid || uop.uop_opcode !== `UOP_MOV || uop.uop_immediate[15:0] !== 16'h1234 ||
            uop.uop_insn_eip !== 32'h1001 || uop.uop_next_eip !== 32'h1004)
            $fatal(1, "FAIL: immediate conversion");
        flush = 1'b1;
        @(negedge clk);
        if (valid)
            $fatal(1, "FAIL: flushed uop still visible");
        $display("dec_uop_tb PASS");
        $finish;
    end
endmodule
