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
//  File       : reg_exu_pipeline_reg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Pass register operands and control to execution.
// ----------------------------------------------------------------------------
//  Description:
//  Micro-op fields, register operands and flags propagate combinationally.
//  The interface retains its existing clock and control ports for integration.
//  Execution transaction state holds multicycle operations while IFU stalls.
// ============================================================================

`include "openx86_defs.h.sv"

module reg_exu_pipeline_reg (
    input  logic              i_uop_valid, // Indicates a valid micro-operation transfer
    input  micro_op_t         i_uop, // Micro-operation
    input  logic      [31: 0] i_src1_data, // Source 1 data
    input  logic      [31: 0] i_src2_data, // Source 2 data
    input  logic      [31: 0] i_src3_data, // Src3 data
    input  logic              i_flag_cf, // Flag carry flag
    input  logic              i_flag_pf, // Flag page fault
    input  logic              i_flag_af, // Flag auxiliary carry flag
    input  logic              i_flag_zf, // Flag zero flag
    input  logic              i_flag_sf, // Flag sf
    input  logic              i_flag_of, // Flag of
    input  logic              i_enable, // Enables the interface
    input  logic              i_flush, // Flush
    output logic              o_stage_valid, // Indicates a valid stage transfer
    output micro_op_t         o_uop, // Micro-operation
    output logic      [31: 0] o_src1_data, // Source 1 data
    output logic      [31: 0] o_src2_data, // Source 2 data
    output logic      [31: 0] o_src3_data, // Src3 data
    output logic              o_flag_cf, // Flag carry flag
    output logic              o_flag_pf, // Flag page fault
    output logic              o_flag_af, // Flag auxiliary carry flag
    output logic              o_flag_zf, // Flag zero flag
    output logic              o_flag_sf, // Flag sf
    output logic              o_flag_of, // Flag of
    input  logic              clk, // Module clock
    input  logic              rst_n // Active-low reset
);

    // Register reads and execution share a combinational path. Transaction
    // state remains in the execution units while the current operation waits.
    assign o_stage_valid = i_uop_valid;
    assign o_uop         = i_uop;
    assign o_src1_data   = i_src1_data;
    assign o_src2_data   = i_src2_data;
    assign o_src3_data   = i_src3_data;
    assign o_flag_cf     = i_flag_cf;
    assign o_flag_pf     = i_flag_pf;
    assign o_flag_af     = i_flag_af;
    assign o_flag_zf     = i_flag_zf;
    assign o_flag_sf     = i_flag_sf;
    assign o_flag_of     = i_flag_of;
endmodule
