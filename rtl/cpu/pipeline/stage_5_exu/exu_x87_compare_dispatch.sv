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
//  File        : exu_x87_compare_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select x87 comparison requests
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_x87_compare_req.h.sv"

module exu_x87_compare_dispatch (
    input  logic                 [ 5: 0] i_subop,
    input  logic                 [79: 0] i_sti,
    input  logic                 [79: 0] i_mem,
    input  logic                         i_mem_access,
    output exu_x87_compare_req_t         o_req
);

    exu_x87_compare_req_t req_fcom;
    exu_x87_compare_req_t req_fcomp;
    exu_x87_compare_req_t req_fcompp;
    exu_x87_compare_req_t req_fucom;
    exu_x87_compare_req_t req_fucomp;
    exu_x87_compare_req_t req_fucompp;
    exu_x87_compare_req_t req_fcomi;
    exu_x87_compare_req_t req_fcomip;
    exu_x87_compare_req_t req_fucomi;
    exu_x87_compare_req_t req_fucomip;
    exu_x87_compare_req_t req_ftst;

    exu_x87_fcom u_fcom (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fcom)
    );
    exu_x87_fcomp u_fcomp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fcomp)
    );
    exu_x87_fcompp u_fcompp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fcompp)
    );
    exu_x87_fucom u_fucom (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fucom)
    );
    exu_x87_fucomp u_fucomp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fucomp)
    );
    exu_x87_fucompp u_fucompp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fucompp)
    );
    exu_x87_fcomi u_fcomi (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fcomi)
    );
    exu_x87_fcomip u_fcomip (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fcomip)
    );
    exu_x87_fucomi u_fucomi (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fucomi)
    );
    exu_x87_fucomip u_fucomip (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fucomip)
    );
    exu_x87_ftst u_ftst (
        .o_req (req_ftst)
    );

    always_comb begin
        o_req = '0;
        case (i_subop)
            `EXE_X87_FCOM: o_req = req_fcom;
            `EXE_X87_FCOMP: o_req = req_fcomp;
            `EXE_X87_FCOMPP: o_req = req_fcompp;
            `EXE_X87_FUCOM: o_req = req_fucom;
            `EXE_X87_FUCOMP: o_req = req_fucomp;
            `EXE_X87_FUCOMPP: o_req = req_fucompp;
            `EXE_X87_FCOMI: o_req = req_fcomi;
            `EXE_X87_FCOMIP: o_req = req_fcomip;
            `EXE_X87_FUCOMI: o_req = req_fucomi;
            `EXE_X87_FUCOMIP: o_req = req_fucomip;
            `EXE_X87_FTST: o_req = req_ftst;
            default: ;
        endcase
    end

endmodule
