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
//  File       : exu_shift_shld.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SHLD execution unit performing double-precision shift left across a
//  destination and source register.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data, i_src2_data, i_ecx, i_immediate,
//  i_has_imm and i_mem_size.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result.result = result; o_result.cf =
//  result_flags_valid ? carry_out_bit : 1'b0; o_result.pf = result_flags_valid
//  ? compute_pf(result) : 1'b0; o_result.af = 1'b0; o_result.zf =
//  result_flags_valid ? compute_zf(result) : 1'b0.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_shift_shld (
    input  logic        [31: 0] i_src1_data,
    input  logic        [31: 0] i_src2_data,
    input  logic        [31: 0] i_ecx,
    input  logic        [31: 0] i_immediate,
    input  logic                i_has_imm,
    input  logic        [1: 0]  i_mem_size,
    output exu_result_t         o_result
);

    logic [31: 0] dest;
    logic [31: 0] src;
    logic [ 4: 0] shift_count;
    logic [63: 0] combined;
    logic [63: 0] shifted;
    logic [31: 0] result;
    logic         result_flags_valid;
    logic         carry_out_bit;
    logic         result_msb;
    logic         dest_msb;

    assign dest               = i_src1_data;
    assign src                = i_src2_data;
    // Imm form: count in immediate; CL form: count in CL (not fill reg)
    assign shift_count        = exu_select_count(i_has_imm, i_immediate, i_ecx);
    assign combined           = (i_mem_size == 2'b01) ?
                                {32'h0, dest[15: 0], src[15: 0]} : {dest, src};
    assign shifted            = combined << shift_count;
    assign result             = (i_mem_size == 2'b01) ?
                                {16'h0, shifted[31: 16]} : shifted[63: 32];
    assign result_flags_valid = (shift_count != 5'd0);
    assign carry_out_bit      = (i_mem_size == 2'b01) ?
                                dest[(5'd16 - shift_count) & 5'h0f] : dest[5'd0 - shift_count];
    assign result_msb         = (i_mem_size == 2'b01) ? result[15] : result[31];
    assign dest_msb           = (i_mem_size == 2'b01) ? dest[15] : dest[31];

    assign o_result.result           = result;
    assign o_result.cf               = result_flags_valid ? carry_out_bit : 1'b0;
    assign o_result.pf               = result_flags_valid ? compute_pf(result) : 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = result_flags_valid ? compute_zf(result) : 1'b0;
    assign o_result.sf               = result_flags_valid ? compute_sf(result) : 1'b0;
    assign o_result.of               = (shift_count == 5'd1) ? (result_msb ^ dest_msb) : 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
