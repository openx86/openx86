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
//  File       : uop_queue_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify the micro-op FIFO and dispatch tags.
// ----------------------------------------------------------------------------
//  Description:
//  Exercises fill/backpressure, full dequeue, wraparound and flush.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module uop_queue_tb;
    logic      clk;
    logic      rst_n;
    logic      push;
    logic      flush;
    logic      push_ready;
    logic      valid;
    logic      pop;
    micro_op_t input_uop;
    micro_op_t output_uop;

    uop_queue dut (
        .i_uop          (input_uop),
        .i_stage2_fire  (push),
        .i_flush        (flush),
        .o_stage2_ready (push_ready),
        .o_stage_valid  (valid),
        .o_uop          (output_uop),
        .i_stage4_ready (pop),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n     = 1'b0;
        input_uop = '0;
        push      = 1'b0;
        flush     = 1'b0;
        pop       = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        input_uop.uop_opcode = `UOP_ADD;
        input_uop.uop_valid = 1'b1;
        push = 1'b1;
        for (int i = 0; i < 8; i++) begin
            if (!push_ready)
                $fatal(1, "FAIL: early queue backpressure");
            input_uop.uop_immediate = 32'(i);
            @(negedge clk);
        end
        push = 1'b0;
        if (push_ready || !valid)
            $fatal(1, "FAIL: queue full");
        repeat (2) @(negedge clk);
        if (output_uop.uop_immediate !== 32'd0 || output_uop.uop_seq !== 16'd0)
            $fatal(1, "FAIL: stalled head changed");
        pop = 1'b1;
        for (int i = 0; i < 8; i++) begin
            if (!valid || output_uop.uop_immediate !== 32'(i) || output_uop.uop_seq !== 16'(i))
                $fatal(1, "FAIL: FIFO order or dispatch tag");
            @(negedge clk);
        end
        if (valid || !push_ready)
            $fatal(1, "FAIL: queue empty");
        pop = 1'b0;
        push = 1'b1;
        @(negedge clk);
        push = 1'b0;
        if (!valid || output_uop.uop_seq !== 16'd8)
            $fatal(1, "FAIL: queue wraparound");
        flush = 1'b1;
        @(negedge clk);
        flush = 1'b0;
        if (valid || !push_ready)
            $fatal(1, "FAIL: flush");
        push = 1'b1;
        @(negedge clk);
        if (!valid || output_uop.uop_seq !== 16'd9)
            $fatal(1, "FAIL: dispatch tag reset by flush");
        $display("uop_queue_tb PASS");
        $finish;
    end
endmodule
