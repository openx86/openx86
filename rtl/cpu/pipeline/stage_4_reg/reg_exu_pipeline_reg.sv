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
    input  logic              i_uop_valid,
    input  micro_op_t         i_uop,
    input  logic      [31: 0] i_src1_data,
    input  logic      [31: 0] i_src2_data,
    input  logic      [31: 0] i_src3_data,
    input  logic              i_flag_cf,
    input  logic              i_flag_pf,
    input  logic              i_flag_af,
    input  logic              i_flag_zf,
    input  logic              i_flag_sf,
    input  logic              i_flag_of,
    input  logic              i_enable,
    input  logic              i_flush,
    output logic              o_stage_valid,
    output micro_op_t         o_uop,
    output logic      [31: 0] o_src1_data,
    output logic      [31: 0] o_src2_data,
    output logic      [31: 0] o_src3_data,
    output logic              o_flag_cf,
    output logic              o_flag_pf,
    output logic              o_flag_af,
    output logic              o_flag_zf,
    output logic              o_flag_sf,
    output logic              o_flag_of,
    input  logic              clk,
    input  logic              rst_n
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
