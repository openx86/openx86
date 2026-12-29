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
//  File       : pipeline_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Pipeline stall and flush controller coordinating stage ready/valid
//  handshakes and branch/interrupt redirection.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_branch_taken, i_mem_stall,
//  i_multicycle_stall, i_exception_valid and i_hlt.
//
//  The output interface includes o_stall_ifu, o_stall_dec, o_stall_reg,
//  o_stall_exu, o_flush_ifu, o_flush_dec, o_flush_reg, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates halted_r.
//
//  Continuous assignments include o_stall_ifu = i_mem_stall |
//  i_multicycle_stall | halted_r; o_stall_dec = i_mem_stall |
//  i_multicycle_stall | halted_r; o_stall_reg = i_mem_stall |
//  i_multicycle_stall; o_stall_exu = i_mem_stall; o_flush_ifu = i_branch_taken
//  | i_exception_valid.
//
//  Latch the HLT state and clear it on reset or a waking event.
// ============================================================================

module pipeline_controller (
    input  logic  i_branch_taken,
    input  logic  i_mem_stall,
    input  logic  i_multicycle_stall,
    input  logic  i_exception_valid,
    input  logic  i_hlt,
    output logic  o_stall_ifu,
    output logic  o_stall_dec,
    output logic  o_stall_reg,
    output logic  o_stall_exu,
    output logic  o_flush_ifu,
    output logic  o_flush_dec,
    output logic  o_flush_reg,
    output logic  o_flush_exu,
    output logic  o_halted,
    input  logic  clk,
    input  logic  rst_n
);

    logic halted_r;

    assign o_stall_ifu = i_mem_stall | i_multicycle_stall | halted_r;
    assign o_stall_dec = i_mem_stall | i_multicycle_stall | halted_r;
    assign o_stall_reg = i_mem_stall | i_multicycle_stall;
    assign o_stall_exu = i_mem_stall;

    assign o_flush_ifu = i_branch_taken | i_exception_valid;
    assign o_flush_dec = i_branch_taken | i_exception_valid;
    assign o_flush_reg = i_branch_taken | i_exception_valid;
    assign o_flush_exu = i_exception_valid;

    assign o_halted = halted_r;

    // Functional block: Latch the HLT state and clear it on reset or a waking event.
    always_ff @(posedge clk or negedge rst_n) begin : ff_halt
        if (~rst_n) begin
            halted_r <= 1'b0;
        end else if (i_exception_valid) begin
            halted_r <= 1'b0;
        end else if (i_hlt) begin
            halted_r <= 1'b1;
        end
    end

endmodule
