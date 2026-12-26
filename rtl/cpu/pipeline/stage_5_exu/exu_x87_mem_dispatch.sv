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
//  File        : exu_x87_mem_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select x87 memory and state requests
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_x87_mem_req.h.sv"

module exu_x87_mem_dispatch (
    input  logic             [ 5: 0] i_subop,
    input  logic             [10: 0] i_opcode,
    input  logic             [79: 0] i_sti,
    output exu_x87_mem_req_t         o_req
);

    exu_x87_mem_req_t req_fld;
    exu_x87_mem_req_t req_fld80;
    exu_x87_mem_req_t req_fild;
    exu_x87_mem_req_t req_fild16;
    exu_x87_mem_req_t req_fbld;
    exu_x87_mem_req_t req_fst;
    exu_x87_mem_req_t req_fstp;
    exu_x87_mem_req_t req_fstp80;
    exu_x87_mem_req_t req_fist;
    exu_x87_mem_req_t req_fistp;
    exu_x87_mem_req_t req_fist16;
    exu_x87_mem_req_t req_fistp16;
    exu_x87_mem_req_t req_fbstp;
    exu_x87_mem_req_t req_fldcw;
    exu_x87_mem_req_t req_fstcw;
    exu_x87_mem_req_t req_fstsw;
    exu_x87_mem_req_t req_finit;
    exu_x87_mem_req_t req_fclex;
    exu_x87_mem_req_t req_fincstp;
    exu_x87_mem_req_t req_fdecstp;
    exu_x87_mem_req_t req_fld_sti;
    exu_x87_mem_req_t req_fwait;
    exu_x87_mem_req_t req_fnop;

    exu_x87_fld u_fld (
        .o_req (req_fld)
    );
    exu_x87_fld80 u_fld80 (
        .o_req (req_fld80)
    );
    exu_x87_fild u_fild (
        .o_req (req_fild)
    );
    exu_x87_fild16 u_fild16 (
        .o_req (req_fild16)
    );
    exu_x87_fbld u_fbld (
        .o_req (req_fbld)
    );
    exu_x87_fst u_fst (
        .o_req (req_fst)
    );
    exu_x87_fstp u_fstp (
        .o_req (req_fstp)
    );
    exu_x87_fstp80 u_fstp80 (
        .o_req (req_fstp80)
    );
    exu_x87_fist u_fist (
        .o_req (req_fist)
    );
    exu_x87_fistp u_fistp (
        .o_req (req_fistp)
    );
    exu_x87_fist16 u_fist16 (
        .o_req (req_fist16)
    );
    exu_x87_fistp16 u_fistp16 (
        .o_req (req_fistp16)
    );
    exu_x87_fbstp u_fbstp (
        .o_req (req_fbstp)
    );
    exu_x87_fldcw u_fldcw (
        .o_req (req_fldcw)
    );
    exu_x87_fstcw u_fstcw (
        .o_req (req_fstcw)
    );
    exu_x87_fstsw u_fstsw (
        .o_req (req_fstsw)
    );
    exu_x87_finit u_finit (
        .o_req (req_finit)
    );
    exu_x87_fclex u_fclex (
        .o_req (req_fclex)
    );
    exu_x87_fincstp u_fincstp (
        .o_req (req_fincstp)
    );
    exu_x87_fdecstp u_fdecstp (
        .o_req (req_fdecstp)
    );
    exu_x87_fld_sti u_fld_sti (
        .i_sti (i_sti),
        .o_req (req_fld_sti)
    );
    exu_x87_fwait u_fwait (
        .o_req (req_fwait)
    );
    exu_x87_fnop u_fnop (
        .o_req (req_fnop)
    );

    always_comb begin
        o_req = '0;
        case (i_subop)
            `EXE_X87_FLD: o_req = req_fld;
            `EXE_X87_FLD80: o_req = req_fld80;
            `EXE_X87_FILD: o_req = req_fild;
            `EXE_X87_FILD16: o_req = req_fild16;
            `EXE_X87_FST: o_req = req_fst;
            `EXE_X87_FSTP: o_req = req_fstp;
            `EXE_X87_FSTP80: o_req = req_fstp80;
            `EXE_X87_FIST: o_req = req_fist;
            `EXE_X87_FISTP: o_req = req_fistp;
            `EXE_X87_FIST16: o_req = req_fist16;
            `EXE_X87_FISTP16: o_req = req_fistp16;
            `EXE_X87_FLDCW: o_req = req_fldcw;
            `EXE_X87_FSTCW: o_req = req_fstcw;
            `EXE_X87_FSTSW: o_req = req_fstsw;
            `EXE_X87_FINIT: o_req = req_finit;
            `EXE_X87_FCLEX: o_req = req_fclex;
            `EXE_X87_FINCSTP: o_req = req_fincstp;
            `EXE_X87_FDECSTP: o_req = req_fdecstp;
            `EXE_X87_FLD_STI: o_req = req_fld_sti;
            `EXE_X87_FWAIT: o_req = req_fwait;
            `EXE_X87_FNOP: begin
                if (i_opcode[10: 8] == 3'd7 && i_opcode[7: 6] != 2'b11 && i_opcode[5: 3] == 3'b100) o_req = req_fbld;
                else if (i_opcode[10: 8] == 3'd7 && i_opcode[7: 6] != 2'b11 && i_opcode[5: 3] == 3'b110) o_req = req_fbstp;
                else o_req = req_fnop;
            end
            default: ;
        endcase
    end

endmodule
