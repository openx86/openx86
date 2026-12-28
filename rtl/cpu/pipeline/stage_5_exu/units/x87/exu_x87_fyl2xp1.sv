// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : exu_x87_fyl2xp1.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FYL2XP1 special-case execution.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_a, i_b, i_exp, i_sig and i_round.
//
//  The output interface includes o_special.
//
//  Helper functions used by the module include f_inf and f_zero.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fyl2xp1 (
    input  logic                   [79: 0] i_a,
    input  logic                   [79: 0] i_b,
    input  logic signed            [31: 0] i_exp,
    input  logic                   [63: 0] i_sig,
    input  logic                   [1: 0]  i_round,
    output exu_x87_trans_special_t         o_special
);

    localparam logic [3: 0] LP_OP = 4'h9;
    localparam logic [179: 0] LP_PI = 180'h00003243f6a8885a308d313198a2e03707344a4093822;
    localparam logic [179: 0] LP_PIO2 = 180'h00001921fb54442d18469898cc51701b839a252049c11;
    localparam logic [179: 0] LP_PIO4 = 180'h00000c90fdaa22168c234c4c6628b80dc1cd129024e08;
    localparam logic [79: 0] LP_INF = 80'h7fff_8000_0000_0000_0000;
    localparam logic [79: 0] LP_INDEF = 80'hffff_c000_0000_0000_0000;
    localparam logic [79: 0] LP_FPONE = 80'h3fff_8000_0000_0000_0000;

    function automatic logic f_inf(input logic [79: 0] value);
        return value[78: 0] == {15'h7fff, 64'h8000_0000_0000_0000};
    endfunction

    function automatic logic f_zero(input logic [79: 0] value);
        return value[78: 0] == 79'd0;
    endfunction

    always_comb begin
        o_special         = '0;
        o_special.special = 1'b1;
        o_special.aux     = LP_FPONE;
        if ((LP_OP == 4'h1 && i_a[79] && !f_zero(i_a)) ||
            (LP_OP == 4'h9 && i_a[79] && (f_inf(i_a) || i_exp > 0 ||
             (i_exp == 0 && i_sig > 64'h8000_0000_0000_0000)))) begin
            o_special.result   = LP_INDEF;
            o_special.flags[0] = 1'b1;
        end else if ((LP_OP == 4'h1 && f_zero(i_a)) ||
                     (LP_OP == 4'h9 && i_a[79] && i_exp == 0 &&
                      i_sig == 64'h8000_0000_0000_0000)) begin
            if (f_zero(i_b)) begin
                o_special.result   = LP_INDEF;
                o_special.flags[0] = 1'b1;
            end else if (f_inf(i_b)) begin
                o_special.result = {~i_b[79], LP_INF[78: 0]};
            end else begin
                o_special.result   = {~i_b[79], LP_INF[78: 0]};
                o_special.flags[2] = 1'b1;
            end
        end else if (f_inf(i_a)) begin
            if (f_zero(i_b)) begin
                o_special.result   = LP_INDEF;
                o_special.flags[0] = 1'b1;
            end else
                o_special.result = {i_b[79], LP_INF[78: 0]};
        end else if ((LP_OP == 4'h1 && i_exp == 0 && i_sig == 64'h8000_0000_0000_0000) ||
                     (LP_OP == 4'h9 && f_zero(i_a))) begin
            if (f_inf(i_b)) begin
                o_special.result   = LP_INDEF;
                o_special.flags[0] = 1'b1;
            end else
                o_special.result = {i_b[79] ^ (LP_OP == 4'h9 && i_a[79]), 79'd0};
        end else if (f_inf(i_b) || f_zero(i_b)) begin
            o_special.result = {i_b[79] ^ (LP_OP == 4'h1 ? i_exp < 0 : i_a[79]),
                              f_inf(i_b) ? LP_INF[78: 0] : 79'd0};
        end else begin
            o_special.special = 1'b0;
        end
    end

endmodule
