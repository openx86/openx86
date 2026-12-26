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
//  File        : exu_x87_arith_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select x87 arithmetic requests from individual execution units
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_x87_arith_req.h.sv"

module exu_x87_arith_dispatch (
    input  logic               [ 5: 0] i_subop,
    input  logic               [10: 0] i_opcode,
    input  logic               [79: 0] i_st0,
    input  logic               [79: 0] i_sti,
    input  logic               [79: 0] i_st1,
    input  logic               [79: 0] i_mem,
    input  logic                       i_mem_access,
    output exu_x87_arith_req_t         o_req
);

    exu_x87_arith_req_t req_fadd;
    exu_x87_arith_req_t req_fadd_sti;
    exu_x87_arith_req_t req_faddp;
    exu_x87_arith_req_t req_fsub;
    exu_x87_arith_req_t req_fsubr;
    exu_x87_arith_req_t req_fsub_sti;
    exu_x87_arith_req_t req_fsubr_sti;
    exu_x87_arith_req_t req_fsubp;
    exu_x87_arith_req_t req_fsubrp;
    exu_x87_arith_req_t req_fmul;
    exu_x87_arith_req_t req_fmul_sti;
    exu_x87_arith_req_t req_fmulp;
    exu_x87_arith_req_t req_fdiv;
    exu_x87_arith_req_t req_fdivr;
    exu_x87_arith_req_t req_fdiv_sti;
    exu_x87_arith_req_t req_fdivr_sti;
    exu_x87_arith_req_t req_fdivp;
    exu_x87_arith_req_t req_fdivrp;
    exu_x87_arith_req_t req_fsqrt;
    exu_x87_arith_req_t req_frndint;
    exu_x87_arith_req_t req_fprem;
    exu_x87_arith_req_t req_fprem1;
    exu_x87_arith_req_t req_fscale;

    exu_x87_fadd u_fadd (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fadd)
    );
    exu_x87_fadd_sti u_fadd_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fadd_sti)
    );
    exu_x87_faddp u_faddp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_faddp)
    );
    exu_x87_fsub u_fsub (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fsub)
    );
    exu_x87_fsubr u_fsubr (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fsubr)
    );
    exu_x87_fsub_sti u_fsub_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fsub_sti)
    );
    exu_x87_fsubr_sti u_fsubr_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fsubr_sti)
    );
    exu_x87_fsubp u_fsubp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fsubp)
    );
    exu_x87_fsubrp u_fsubrp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fsubrp)
    );
    exu_x87_fmul u_fmul (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fmul)
    );
    exu_x87_fmul_sti u_fmul_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fmul_sti)
    );
    exu_x87_fmulp u_fmulp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fmulp)
    );
    exu_x87_fdiv u_fdiv (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fdiv)
    );
    exu_x87_fdivr u_fdivr (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (req_fdivr)
    );
    exu_x87_fdiv_sti u_fdiv_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fdiv_sti)
    );
    exu_x87_fdivr_sti u_fdivr_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fdivr_sti)
    );
    exu_x87_fdivp u_fdivp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fdivp)
    );
    exu_x87_fdivrp u_fdivrp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (req_fdivrp)
    );
    exu_x87_fsqrt u_fsqrt (
        .i_st0 (i_st0),
        .o_req (req_fsqrt)
    );
    exu_x87_frndint u_frndint (
        .i_st0 (i_st0),
        .o_req (req_frndint)
    );
    exu_x87_fprem u_fprem (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (req_fprem)
    );
    exu_x87_fprem1 u_fprem1 (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (req_fprem1)
    );
    exu_x87_fscale u_fscale (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (req_fscale)
    );

    always_comb begin
        o_req = '0;
        case (i_subop)
            `EXE_X87_FADD: o_req = req_fadd;
            `EXE_X87_FADD_STI: o_req = req_fadd_sti;
            `EXE_X87_FADDP: o_req = req_faddp;
            `EXE_X87_FSUB: o_req = req_fsub;
            `EXE_X87_FSUBR: o_req = req_fsubr;
            `EXE_X87_FSUB_STI: o_req = req_fsub_sti;
            `EXE_X87_FSUBR_STI: o_req = req_fsubr_sti;
            `EXE_X87_FSUBP: o_req = req_fsubp;
            `EXE_X87_FSUBRP: o_req = req_fsubrp;
            `EXE_X87_FMUL: o_req = req_fmul;
            `EXE_X87_FMUL_STI: o_req = req_fmul_sti;
            `EXE_X87_FMULP: o_req = req_fmulp;
            `EXE_X87_FDIV: o_req = req_fdiv;
            `EXE_X87_FDIVR: o_req = req_fdivr;
            `EXE_X87_FDIV_STI: o_req = req_fdiv_sti;
            `EXE_X87_FDIVR_STI: o_req = req_fdivr_sti;
            `EXE_X87_FDIVP: o_req = req_fdivp;
            `EXE_X87_FDIVRP: o_req = req_fdivrp;
            `EXE_X87_FSQRT: o_req = req_fsqrt;
            `EXE_X87_FRNDINT: o_req = req_frndint;
            `EXE_X87_FNOP: begin
                if (i_opcode == 11'h1f8) o_req = req_fprem;
                else if (i_opcode == 11'h1f5) o_req = req_fprem1;
                else if (i_opcode == 11'h1fd) o_req = req_fscale;
            end
            default: ;
        endcase
    end

endmodule
