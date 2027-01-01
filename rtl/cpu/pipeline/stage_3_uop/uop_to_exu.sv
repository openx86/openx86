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
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Pass the current micro-op to register read and execution.
// ----------------------------------------------------------------------------
//  Description:
//  Micro-op data and validity propagate combinationally. Downstream readiness
//  propagates to the producer. Flush is handled at the fetch/decode boundary
//  so the current branch result can reach writeback.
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

    // Transfer the current operation combinationally. Flush discards it at
    // the fetch/decode boundary and must not suppress its own branch result.
    assign o_stage3_ready = i_exu_ready;
    assign o_uop_valid    = i_uop_valid;
    assign o_uop          = i_uop;
endmodule
