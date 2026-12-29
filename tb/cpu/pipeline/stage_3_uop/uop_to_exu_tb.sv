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
//  File       : uop_to_exu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify micro-op pipeline register behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify micro-op pipeline register behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module uop_to_exu_tb;

    logic      clk;
    logic      rst_n;
    logic      i_uop_valid;
    micro_op_t i_uop;
    logic      i_exu_ready;
    logic      i_flush;
    logic      o_stage3_ready;
    logic      o_uop_valid;
    micro_op_t o_uop;

    uop_to_exu dut (
        .i_uop_valid    (i_uop_valid),
        .i_uop          (i_uop),
        .i_exu_ready    (i_exu_ready),
        .o_stage3_ready (o_stage3_ready),
        .o_uop_valid    (o_uop_valid),
        .o_uop          (o_uop),
        .i_flush        (i_flush),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n       = 1'b0;
        i_uop_valid = 1'b0;
        i_uop       = '0;
        i_exu_ready = 1'b0;
        i_flush     = 1'b0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_uop_valid = 1'b1;
        i_uop.uop_opcode = `UOP_ADD;
        i_exu_ready = 1'b1;
        @(negedge clk);
        #1;
        if (!o_stage3_ready || !o_uop_valid || o_uop.uop_opcode != `UOP_ADD)
            $fatal(1, "FAIL capture");
        i_exu_ready = 1'b0;
        i_uop.uop_opcode = `UOP_NOP;
        @(negedge clk);
        #1;
        if (o_stage3_ready || !o_uop_valid || o_uop.uop_opcode != `UOP_ADD)
            $fatal(1, "FAIL hold");
        i_flush = 1'b1;
        @(negedge clk);
        #1;
        if (o_uop_valid)
            $fatal(1, "FAIL flush");
        $display("PASS uop_to_exu_tb");
        $finish;
    end

endmodule
