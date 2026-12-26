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
//  File        : exu_x87_alu.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 floating-point ALU (80-bit extended precision path)
// ----------------------------------------------------------------------------
//  Module Overview:
//  80-bit extended-precision x87 arithmetic datapath performing add,
//  subtract, multiply, divide, compare and transcendental helper operations.
// ============================================================================

module exu_x87_alu (
    input  logic         i_op_add,
    input  logic         i_op_sub,
    input  logic         i_op_mul,
    input  logic         i_op_div,
    input  logic [ 1: 0] i_round_mode,
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_sti,
    output logic [79: 0] o_result,
    output logic         o_divide_by_zero,
    output logic         o_invalid_op
);

    localparam logic [14: 0] LP_EXP_BIAS = 15'd16383;

    logic         st0_sign;
    logic         sti_sign;
    logic [14: 0] st0_exp;
    logic [14: 0] sti_exp;
    logic [63: 0] st0_sig;
    logic [63: 0] sti_sig;
    logic         st0_zero;
    logic         sti_zero;
    logic [14: 0] res_exp;
    logic [63: 0] res_sig;
    logic         res_sign;
    logic [63: 0] st0_sig_eff;
    logic [63: 0] sti_sig_eff;
    logic [14: 0] larger_exp;
    logic [14: 0] exponent_difference;
    logic [63: 0] larger_significand;
    logic [63: 0] smaller_significand;
    logic          larger_sign;
    logic [63: 0] aligned_significand;
    logic [64: 0] significand_sum;
    logic          add_magnitudes;
    logic          st0_larger;
    logic [127: 0] product_wide;
    logic [127: 0] quotient_wide;
    logic          st0_inf;
    logic          sti_inf;
    logic          st0_nan;
    logic          sti_nan;

    assign st0_inf = (st0_exp == 15'h7fff) && (st0_sig == 64'h8000_0000_0000_0000);
    assign sti_inf = (sti_exp == 15'h7fff) && (sti_sig == 64'h8000_0000_0000_0000);
    assign st0_nan = (st0_exp == 15'h7fff) && (st0_sig[62: 0] != 63'd0);
    assign sti_nan = (sti_exp == 15'h7fff) && (sti_sig[62: 0] != 63'd0);

    assign st0_sign = i_st0[79];
    assign sti_sign = i_sti[79];
    assign st0_exp  = i_st0[78: 64];
    assign sti_exp  = i_sti[78: 64];
    assign st0_sig  = i_st0[63: 0];
    assign sti_sig  = i_sti[63: 0];

    assign st0_zero    = (st0_exp == 15'h0) && (st0_sig == 64'h0);
    assign sti_zero    = (sti_exp == 15'h0) && (sti_sig == 64'h0);
    assign st0_sig_eff = st0_sig[63] ? st0_sig : {1'b1, st0_sig[62: 0]};
    assign sti_sig_eff = sti_sig[63] ? sti_sig : {1'b1, sti_sig[62: 0]};

    assign st0_larger          = (st0_exp > sti_exp) ||
                                 ((st0_exp == sti_exp) && (st0_sig_eff >= sti_sig_eff));
    assign larger_exp          = st0_larger ? st0_exp     : sti_exp;
    assign exponent_difference = (st0_exp >= sti_exp) ? st0_exp - sti_exp : sti_exp - st0_exp;
    assign larger_significand  = st0_larger ? st0_sig_eff : sti_sig_eff;
    assign smaller_significand = st0_larger ? sti_sig_eff : st0_sig_eff;
    assign larger_sign         = st0_larger ? st0_sign : (sti_sign ^ i_op_sub);
    assign aligned_significand = (exponent_difference >= 15'd64) ?
                                  64'h0 : (smaller_significand >> exponent_difference);
    assign significand_sum = {1'b0, larger_significand} + {1'b0, aligned_significand};
    assign add_magnitudes  = st0_sign == (sti_sign ^ i_op_sub);

    // Functional block: Perform x87 arithmetic on 80-bit extended operands and report divide-by-zero/invalid operations.
    always_comb begin
        o_result         = i_st0;
        o_divide_by_zero = 1'b0;
        o_invalid_op     = 1'b0;
        res_exp          = st0_exp;
        res_sig          = st0_sig;
        res_sign         = st0_sign;
        product_wide     = '0;
        quotient_wide    = '0;

        if ((i_op_add | i_op_sub | i_op_mul | i_op_div) && (st0_nan || sti_nan)) begin
            o_result = st0_nan ? i_st0 : i_sti;
            o_result[63] = 1'b1;
            o_result[62] = 1'b1;
            o_invalid_op = (st0_nan && !st0_sig[62]) || (sti_nan && !sti_sig[62]);
        end else if (((i_op_add | i_op_sub) && st0_inf && sti_inf &&
                      (st0_sign != (sti_sign ^ i_op_sub))) ||
                     (i_op_mul && ((st0_inf && sti_zero) || (sti_inf && st0_zero))) ||
                     (i_op_div && ((st0_zero && sti_zero) || (st0_inf && sti_inf)))) begin
            o_result = 80'hffff_c000_0000_0000_0000;
            o_invalid_op = 1'b1;
        end else if ((i_op_add | i_op_sub) && (st0_inf || sti_inf)) begin
            o_result = {st0_inf ? st0_sign : (sti_sign ^ i_op_sub),
                        15'h7fff, 64'h8000_0000_0000_0000};
        end else if (i_op_mul && (st0_inf || sti_inf)) begin
            o_result = {st0_sign ^ sti_sign, 15'h7fff, 64'h8000_0000_0000_0000};
        end else if (i_op_div && st0_inf) begin
            o_result = {st0_sign ^ sti_sign, 15'h7fff, 64'h8000_0000_0000_0000};
        end else if (i_op_div && sti_inf) begin
            o_result = {st0_sign ^ sti_sign, 79'd0};
        end else if (i_op_add | i_op_sub) begin
            if (st0_zero && sti_zero) begin
                o_result = {st0_sign == (sti_sign ^ i_op_sub) ? st0_sign : (i_round_mode == 2'b01), 79'd0};
            end else if (st0_zero) begin
                o_result = i_sti;
                if (i_op_sub) begin
                    o_result[79] = ~i_sti[79];
                end
            end else if (sti_zero) begin
                o_result = i_st0;
            end else begin
                res_exp = larger_exp;
                if (add_magnitudes) begin
                    res_sign = larger_sign;
                    res_sig  = significand_sum[64] ? significand_sum[64: 1] : significand_sum[63: 0];
                    if (significand_sum[64])
                        res_exp = larger_exp + 15'd1;
                end else if (larger_significand >= aligned_significand) begin
                    res_sig  = larger_significand - aligned_significand;
                    res_sign = larger_sign;
                end else begin
                    res_sig  = aligned_significand - larger_significand;
                    res_sign = ~larger_sign;
                end
                if (!add_magnitudes) begin
                    if (res_sig == 64'h0) begin
                        res_exp = 15'h0;
                        res_sign = i_round_mode == 2'b01;
                    end else begin
                        for (int i = 0; i < 63; i++) begin
                            if (!res_sig[63] && res_exp != 15'h0) begin
                                res_sig = res_sig << 1;
                                res_exp = res_exp - 15'd1;
                            end
                        end
                    end
                end
                o_result[79]     = res_sign;
                o_result[78: 64] = res_exp;
                o_result[63: 0]  = res_sig;
            end
        end else if (i_op_mul) begin
            if (st0_zero | sti_zero) begin
                o_result = {st0_sign ^ sti_sign, 79'd0};
            end else begin
                product_wide = st0_sig_eff * sti_sig_eff;
                res_exp      = st0_exp + sti_exp - LP_EXP_BIAS;
                res_sign     = st0_sign ^ sti_sign;
                if (product_wide[127]) begin
                    res_sig = product_wide[127: 64];
                    res_exp = res_exp + 15'd1;
                end else begin
                    res_sig  = product_wide[126: 63];
                end
                o_result[79]     = res_sign;
                o_result[78: 64] = res_exp;
                o_result[63: 0]  = res_sig;
            end
        end else if (i_op_div) begin
            if (sti_zero) begin
                o_divide_by_zero = 1'b1;
                o_result         = {st0_sign ^ sti_sign, 15'h7fff, 64'h8000_0000_0000_0000};
            end else if (st0_zero) begin
                o_result = {st0_sign ^ sti_sign, 79'd0};
            end else begin
                quotient_wide    = {st0_sig_eff, 64'h0} / {64'h0, sti_sig_eff};
                res_exp          = st0_exp - sti_exp + LP_EXP_BIAS;
                res_sign         = st0_sign ^ sti_sign;
                if (quotient_wide[64]) begin
                    res_sig = quotient_wide[64: 1];
                end else begin
                    res_sig = quotient_wide[63: 0];
                    res_exp = res_exp - 15'd1;
                end
                o_result[79]     = res_sign;
                o_result[78: 64] = res_exp;
                o_result[63: 0]  = res_sig;
            end
        end
    end

endmodule
