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
//  File        : exu_x87_trans_special_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select x87 transcendental special-case handling
// ============================================================================

`include "exu_x87_trans_special.h.sv"

module exu_x87_trans_special_dispatch (
    input  logic                   [ 3: 0] i_op,
    input  logic                   [79: 0] i_a,
    input  logic                   [79: 0] i_b,
    input  logic signed            [31: 0] i_exp,
    input  logic                   [63: 0] i_sig,
    input  logic                   [ 1: 0] i_round,
    output exu_x87_trans_special_t         o_special
);

    exu_x87_trans_special_t result_f2xm1;
    exu_x87_trans_special_t result_fyl2x;
    exu_x87_trans_special_t result_fptan;
    exu_x87_trans_special_t result_fpatan;
    exu_x87_trans_special_t result_fyl2xp1;
    exu_x87_trans_special_t result_fsincos;
    exu_x87_trans_special_t result_fsin;
    exu_x87_trans_special_t result_fcos;

    exu_x87_f2xm1 u_f2xm1 (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_f2xm1)
    );
    exu_x87_fyl2x u_fyl2x (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fyl2x)
    );
    exu_x87_fptan u_fptan (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fptan)
    );
    exu_x87_fpatan u_fpatan (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fpatan)
    );
    exu_x87_fyl2xp1 u_fyl2xp1 (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fyl2xp1)
    );
    exu_x87_fsincos u_fsincos (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fsincos)
    );
    exu_x87_fsin u_fsin (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fsin)
    );
    exu_x87_fcos u_fcos (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (result_fcos)
    );

    always_comb begin
        o_special          = '0;
        o_special.special  = 1'b1;
        o_special.result   = 80'hffff_c000_0000_0000_0000;
        o_special.aux      = 80'h3fff_8000_0000_0000_0000;
        o_special.flags[0] = 1'b1;
        case (i_op)
            4'h0: o_special = result_f2xm1;
            4'h1: o_special = result_fyl2x;
            4'h2: o_special = result_fptan;
            4'h3: o_special = result_fpatan;
            4'h9: o_special = result_fyl2xp1;
            4'hb: o_special = result_fsincos;
            4'he: o_special = result_fsin;
            4'hf: o_special = result_fcos;
            default: ;
        endcase
    end

endmodule
