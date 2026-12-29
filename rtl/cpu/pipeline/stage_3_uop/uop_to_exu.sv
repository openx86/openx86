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
//  File       : uop_to_exu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Pipeline register transferring micro-ops from the uop stage to the execute
//  stage.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_uop_valid, i_uop, i_exu_ready and i_flush.
//
//  The output interface includes o_stage3_ready, o_uop_valid and o_uop.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_uop_valid and o_uop.
//
//  Continuous assignments include o_stage3_ready = i_exu_ready.
//
//  Clocked updates include o_uop_valid <= i_uop_valid; o_uop <= i_uop.
// ============================================================================

`include "openx86_defs.h.sv"

module uop_to_exu (
    // =========================
    // Stage 3 inputs (from FIFO output)
    // =========================
    input  logic       i_uop_valid,
    input  micro_op_t  i_uop,

    // =========================
    // Stage 4 handshake (to EXU)
    // =========================
    input  logic       i_exu_ready,
    output logic       o_stage3_ready,
    output logic       o_uop_valid,
    output micro_op_t  o_uop,

    // =========================
    // Pipeline control
    // =========================
    input  logic       i_flush,

    // =========================
    // Clock and reset
    // =========================
    input  logic       clk,
    input  logic       rst_n
);

    // ============================================================
    // Pipeline register: latch when downstream is ready
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            o_uop_valid <= 1'b0;
            o_uop       <= '0;
        end else if (i_flush) begin
            o_uop_valid <= 1'b0;
        end else if (i_exu_ready) begin
            o_uop_valid <= i_uop_valid;
            o_uop       <= i_uop;
        end
    end

    // ============================================================
    // Back-pressure: stage 3 can push when EXU is ready
    // ============================================================
    assign o_stage3_ready = i_exu_ready;

endmodule
