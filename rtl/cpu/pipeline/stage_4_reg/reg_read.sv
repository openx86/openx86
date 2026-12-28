// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : reg_read.sv
//  Author : Chang Wei <changwei1006@gmail.com>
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
    input  micro_op_t         i_uop,
    input  logic      [31: 0] i_gpr_eax,
    input  logic      [31: 0] i_gpr_ebx,
    input  logic      [31: 0] i_gpr_ecx,
    input  logic      [31: 0] i_gpr_edx,
    input  logic      [31: 0] i_gpr_esp,
    input  logic      [31: 0] i_gpr_ebp,
    input  logic      [31: 0] i_gpr_esi,
    input  logic      [31: 0] i_gpr_edi,
    output logic      [31: 0] o_src1_data,
    output logic      [31: 0] o_src2_data,
    output logic      [31: 0] o_src3_data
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
