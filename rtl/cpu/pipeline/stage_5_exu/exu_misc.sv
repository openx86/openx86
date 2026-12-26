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
//  File        : exu_misc.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Miscellaneous execution dispatch
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_misc (
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic i_has_imm,
    input  logic i_af,
    input  logic i_cf,
    input  logic [ 1: 0] i_mem_size,
    input  logic [31: 0] i_cpuid_eax,
    output exu_result_t o_result
);

    exu_result_t result_exu_misc_bswap;
    exu_result_t result_exu_misc_cpuid;
    exu_result_t result_exu_misc_cbw;
    exu_result_t result_exu_misc_cwde;
    exu_result_t result_exu_misc_cdq;
    exu_result_t result_exu_misc_aaa;
    exu_result_t result_exu_misc_aas;
    exu_result_t result_exu_misc_daa;
    exu_result_t result_exu_misc_das;
    exu_result_t result_exu_misc_aam;
    exu_result_t result_exu_misc_aad;

    exu_misc_bswap u_u_exu_misc_bswap (
        .i_src1_data (i_src1_data),
        .o_result    (result_exu_misc_bswap)
    );
    exu_misc_cpuid u_u_exu_misc_cpuid (
        .i_cpuid_eax (i_cpuid_eax),
        .o_result    (result_exu_misc_cpuid)
    );
    exu_misc_cbw u_u_exu_misc_cbw (
        .i_src1_data (i_src1_data),
        .o_result    (result_exu_misc_cbw)
    );
    exu_misc_cwde u_u_exu_misc_cwde (
        .i_src1_data (i_src1_data),
        .o_result    (result_exu_misc_cwde)
    );
    exu_misc_cdq u_u_exu_misc_cdq (
        .i_src1_data (i_src1_data),
        .i_mem_size  (i_mem_size),
        .o_result    (result_exu_misc_cdq)
    );
    exu_misc_aaa u_u_exu_misc_aaa (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .o_result    (result_exu_misc_aaa)
    );
    exu_misc_aas u_u_exu_misc_aas (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .o_result    (result_exu_misc_aas)
    );
    exu_misc_daa u_u_exu_misc_daa (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (result_exu_misc_daa)
    );
    exu_misc_das u_u_exu_misc_das (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (result_exu_misc_das)
    );
    exu_misc_aam u_u_exu_misc_aam (
        .i_src1_data (i_src1_data),
        .o_result    (result_exu_misc_aam)
    );
    exu_misc_aad u_u_exu_misc_aad (
        .i_src1_data (i_src1_data),
        .o_result    (result_exu_misc_aad)
    );

    always_comb begin
        o_result = '0;
        unique case (i_immediate[7: 0])
            `MISC_SUB_BSWAP: o_result = result_exu_misc_bswap;
            `MISC_SUB_CPUID: o_result = result_exu_misc_cpuid;
            `MISC_SUB_CBW: o_result = result_exu_misc_cbw;
            `MISC_SUB_CWDE: o_result = result_exu_misc_cwde;
            `MISC_SUB_CDQ: o_result = result_exu_misc_cdq;
            `MISC_SUB_AAA: o_result = result_exu_misc_aaa;
            `MISC_SUB_AAS: o_result = result_exu_misc_aas;
            `MISC_SUB_DAA: o_result = result_exu_misc_daa;
            `MISC_SUB_DAS: o_result = result_exu_misc_das;
            `MISC_SUB_AAM: o_result = result_exu_misc_aam;
            `MISC_SUB_AAD: o_result = result_exu_misc_aad;
            default: ;
        endcase
    end

endmodule
