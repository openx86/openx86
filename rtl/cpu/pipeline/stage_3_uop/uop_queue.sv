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
//  File       : uop_queue.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FIFO of converted micro-ops with unique dispatch tags.
// ----------------------------------------------------------------------------
//  Description:
//  Buffers the combinational decoder result on the shared decode fire event.
//  The FIFO accepts one micro-op per cycle until full and delivers one
//  micro-op to the register stage when ready. Flush clears queued entries.
//  Each accepted push receives a monotonically advancing 16-bit sequence
//  number so back-to-back identical operations are distinguished in EXU.
// ============================================================================
`include "openx86_defs.h.sv"

module uop_queue (
    input  micro_op_t i_uop, // Micro-operation
    input  logic      i_stage2_fire, // Stage2 fire
    input  logic      i_flush, // Flush
    output logic      o_stage2_ready, // Indicates readiness for stage2
    output logic      o_stage_valid, // Indicates a valid stage transfer
    output micro_op_t o_uop, // Micro-operation
    input  logic      i_stage4_ready, // Indicates readiness for stage4
    input  logic      clk, // Module clock
    input  logic      rst_n // Active-low reset
);

    localparam int LP_UOP_WIDTH   = $bits(micro_op_t); // Width of micro-operation in bits
    localparam int LP_QUEUE_DEPTH = 8; // Queue depth

    micro_op_t                tagged_uop;
    logic [LP_UOP_WIDTH-1: 0] queue_data;
    logic                     queue_empty;
    logic [15: 0]             push_tag_r;

    always_comb begin
        tagged_uop         = i_uop;
        tagged_uop.uop_seq = push_tag_r;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            push_tag_r <= 16'h0000;
        else if (i_stage2_fire && o_stage2_ready && !i_flush)
            push_tag_r <= push_tag_r + 16'd1;
    end

    fifo #(
        .P_DEPTH      (LP_QUEUE_DEPTH),
        .P_DATA_WIDTH (LP_UOP_WIDTH),
        .P_WINDOW     (1),
        .P_PUSH_MAX   (1)
    ) u_queue (
        .i_push_valid  (i_stage2_fire),
        .i_push_data   (tagged_uop),
        .i_push_bytes  (4'd1),
        .o_push_ready  (o_stage2_ready),
        .i_pop_valid   (!queue_empty && i_stage4_ready && !i_flush),
        .i_pop_bytes   (4'd1),
        .o_pop_ready   (),
        .o_window_data (queue_data),
        .o_count       (),
        .o_full        (),
        .o_empty       (queue_empty),
        .i_clear       (i_flush),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    assign o_stage_valid = !queue_empty;
    assign o_uop         = queue_data;
endmodule
