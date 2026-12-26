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
//  File        : exu_flag_ctrl.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Flag control execution dispatch
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_flag_ctrl (
    input  logic i_cf,
    input  logic i_pf,
    input  logic i_af,
    input  logic i_zf,
    input  logic i_sf,
    input  logic i_of,
    input  logic [31: 0] i_immediate,
    output exu_result_t o_result
);

    exu_result_t result_exu_flag_clc;
    exu_result_t result_exu_flag_stc;
    exu_result_t result_exu_flag_cmc;
    exu_result_t result_exu_flag_cld;
    exu_result_t result_exu_flag_std;
    exu_result_t result_exu_flag_cli;
    exu_result_t result_exu_flag_sti;

    exu_flag_clc u_u_exu_flag_clc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_clc)
    );
    exu_flag_stc u_u_exu_flag_stc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_stc)
    );
    exu_flag_cmc u_u_exu_flag_cmc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_cmc)
    );
    exu_flag_cld u_u_exu_flag_cld (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_cld)
    );
    exu_flag_std u_u_exu_flag_std (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_std)
    );
    exu_flag_cli u_u_exu_flag_cli (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_cli)
    );
    exu_flag_sti u_u_exu_flag_sti (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (result_exu_flag_sti)
    );

    always_comb begin
        o_result = '0;
        o_result.cf = i_cf;
        o_result.pf = i_pf;
        o_result.af = i_af;
        o_result.zf = i_zf;
        o_result.sf = i_sf;
        o_result.of = i_of;
        unique case (i_immediate[7: 0])
            8'h01: o_result = result_exu_flag_clc;
            8'h02: o_result = result_exu_flag_stc;
            8'h03: o_result = result_exu_flag_cmc;
            8'h04: o_result = result_exu_flag_cld;
            8'h05: o_result = result_exu_flag_std;
            8'h06: o_result = result_exu_flag_cli;
            8'h07: o_result = result_exu_flag_sti;
            default: ;
        endcase
    end

endmodule
