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
//  File       : reg_read.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Register read stage that fetches GPR and flag operands according to the
//  micro-op and forwards them to the execute stage.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_uop, i_gpr_eax, i_gpr_ebx, i_gpr_ecx,
//  i_gpr_edx, i_gpr_esp, i_gpr_ebp, among others.
//
//  The output interface includes o_src1_data, o_src2_data and o_src3_data.
//
//  Continuous assignments include o_src1_data =
//  gpr_by_idx[i_uop.uop_src1_reg]; o_src2_data =
//  gpr_by_idx[i_uop.uop_src2_reg]; o_src3_data =
//  gpr_by_idx[i_uop.uop_src3_reg]; gpr_by_idx[0] = i_gpr_eax; gpr_by_idx[1] =
//  i_gpr_ecx.
// ============================================================================

`include "openx86_defs.h.sv"

module reg_read (
    input  micro_op_t         i_uop, // Micro-operation
    input  logic      [31: 0] i_gpr_eax, // General-purpose register eax
    input  logic      [31: 0] i_gpr_ebx, // General-purpose register ebx
    input  logic      [31: 0] i_gpr_ecx, // General-purpose register ecx
    input  logic      [31: 0] i_gpr_edx, // General-purpose register edx
    input  logic      [31: 0] i_gpr_esp, // General-purpose register esp
    input  logic      [31: 0] i_gpr_ebp, // General-purpose register ebp
    input  logic      [31: 0] i_gpr_esi, // General-purpose register esi
    input  logic      [31: 0] i_gpr_edi, // General-purpose register edi
    output logic      [31: 0] o_src1_data, // Source 1 data
    output logic      [31: 0] o_src2_data, // Source 2 data
    output logic      [31: 0] o_src3_data // Src3 data
);

    logic [31: 0] gpr_by_idx [0: 7];

    assign gpr_by_idx[0] = i_gpr_eax;
    assign gpr_by_idx[1] = i_gpr_ecx;
    assign gpr_by_idx[2] = i_gpr_edx;
    assign gpr_by_idx[3] = i_gpr_ebx;
    assign gpr_by_idx[4] = i_gpr_esp;
    assign gpr_by_idx[5] = i_gpr_ebp;
    assign gpr_by_idx[6] = i_gpr_esi;
    assign gpr_by_idx[7] = i_gpr_edi;

    assign o_src1_data = gpr_by_idx[i_uop.uop_src1_reg];
    assign o_src2_data = gpr_by_idx[i_uop.uop_src2_reg];
    assign o_src3_data = gpr_by_idx[i_uop.uop_src3_reg];

endmodule
