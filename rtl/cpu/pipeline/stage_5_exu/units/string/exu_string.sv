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
//  File       : exu_string.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  STRING execution unit updating string-operation pointer registers and
//  generating REP/ECX restart hints.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_ecx, i_mem_size,
//  i_is_store, i_df, i_rep, among others.
//
//  The output interface includes o_result, o_rep_restart and o_ecx_next.
//
//  Selection logic uses case decoding on i_mem_size.
//
//  Continuous assignments include o_ecx_next = (i_ecx == 32'd0) ? 32'd0 :
//  (i_ecx - 32'd1); o_rep_restart = (i_rep | i_repne) & (i_ecx > 32'd1) &
//  cond_ok; step = i_df ? (~elem_bytes + 32'd1) : elem_bytes; cond_ok =
//  i_repne ? ~i_zf : 1'b1.
//
//  Compute the next string pointer and memory request for a string operation.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_string (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [31: 0] i_src2_data, // Source 2 data
    input  logic        [31: 0] i_ecx, // Ecx
    input  logic        [1: 0]  i_mem_size, // Memory size
    input  logic                i_is_store, // Indicates whether store
    input  logic                i_df, // Direction flag
    input  logic                i_rep, // Rep
    input  logic                i_repne, // Repne
    input  logic                i_zf, // Zero flag
    output exu_result_t         o_result, // Computed result
    output logic                o_rep_restart, // Rep restart
    output logic        [31: 0] o_ecx_next // Ecx next
);

    logic [31: 0] elem_bytes;
    wire logic [31: 0] step = i_df ? (~elem_bytes + 32'd1) : elem_bytes;
    wire logic         cond_ok = i_repne ? ~i_zf : 1'b1;

    always_comb begin
        unique case (i_mem_size)
            2'b00  : elem_bytes = 32'd1;
            2'b01  : elem_bytes = 32'd2;
            default: elem_bytes = 32'd4;
        endcase
    end
    // REPE continues while ZF=1; REPNE while ZF=0; plain REP ignores ZF
    assign o_ecx_next = (i_ecx == 32'd0) ? 32'd0 : (i_ecx - 32'd1);
    assign o_rep_restart = (i_rep | i_repne) & (i_ecx > 32'd1) & cond_ok;

    // Functional block: Compute the next string pointer and memory request for a string operation.
    always_comb begin
        o_result.result           = i_src1_data + step;
        o_result.cf               = 1'b0;
        o_result.pf               = 1'b0;
        o_result.af               = 1'b0;
        o_result.zf               = 1'b0;
        o_result.sf               = 1'b0;
        o_result.of               = 1'b0;
        o_result.mem_valid        = 1'b1;
        o_result.mem_write_enable = i_is_store;
        o_result.mem_address      = i_src1_data;
        o_result.mem_write_data   = i_src2_data;
    end

endmodule
