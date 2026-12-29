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
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Register operands and control between REG and EXU.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_uop_valid, i_uop, i_src1_data, i_src2_data,
//  i_src3_data, i_flag_cf, i_flag_pf, among others.
//
//  The output interface includes o_stage_valid, o_uop, o_src1_data,
//  o_src2_data, o_src3_data, o_flag_cf, o_flag_pf, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates o_stage_valid, o_uop, o_src1_data, o_src2_data, o_src3_data,
//  o_flag_cf, o_flag_pf, o_flag_af, o_flag_zf, o_flag_sf, among others.
//
//  Clocked updates include o_stage_valid <= i_uop_valid; o_uop <= i_uop;
//  o_src1_data <= i_src1_data; o_src2_data <= i_src2_data; o_src3_data <=
//  i_src3_data; o_flag_cf <= i_flag_cf.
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

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            o_stage_valid <= 1'b0;
            o_uop         <= '0;
            o_src1_data   <= 32'h0;
            o_src2_data   <= 32'h0;
            o_src3_data   <= 32'h0;
            o_flag_cf     <= 1'b0;
            o_flag_pf     <= 1'b0;
            o_flag_af     <= 1'b0;
            o_flag_zf     <= 1'b0;
            o_flag_sf     <= 1'b0;
            o_flag_of     <= 1'b0;
        end else if (i_flush) begin
            o_stage_valid <= 1'b0;
        end else if (i_enable) begin
            o_stage_valid <= i_uop_valid;
            o_uop         <= i_uop;
            o_src1_data   <= i_src1_data;
            o_src2_data   <= i_src2_data;
            o_src3_data   <= i_src3_data;
            o_flag_cf     <= i_flag_cf;
            o_flag_pf     <= i_flag_pf;
            o_flag_af     <= i_flag_af;
            o_flag_zf     <= i_flag_zf;
            o_flag_sf     <= i_flag_sf;
            o_flag_of     <= i_flag_of;
        end
    end

endmodule
