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
//  File       : exu_x87_mem_decode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 07:57:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the x87_mem_decode execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_x87_mem_decode (
    input  logic [5: 0]      i_subop,
    input  logic [10: 0]     i_opcode,
    input  logic [79: 0]     i_sti,
    output exu_x87_mem_req_t o_result
);

    exu_x87_mem_req_t r_fld;
    exu_x87_mem_req_t r_fld80;
    exu_x87_mem_req_t r_fild;
    exu_x87_mem_req_t r_fild16;
    exu_x87_mem_req_t r_fbld;
    exu_x87_mem_req_t r_fst;
    exu_x87_mem_req_t r_fstp;
    exu_x87_mem_req_t r_fstp80;
    exu_x87_mem_req_t r_fist;
    exu_x87_mem_req_t r_fistp;
    exu_x87_mem_req_t r_fist16;
    exu_x87_mem_req_t r_fistp16;
    exu_x87_mem_req_t r_fbstp;
    exu_x87_mem_req_t r_fldcw;
    exu_x87_mem_req_t r_fstcw;
    exu_x87_mem_req_t r_fstsw;
    exu_x87_mem_req_t r_finit;
    exu_x87_mem_req_t r_fclex;
    exu_x87_mem_req_t r_fincstp;
    exu_x87_mem_req_t r_fdecstp;
    exu_x87_mem_req_t r_fld_sti;
    exu_x87_mem_req_t r_fwait;
    exu_x87_mem_req_t r_fnop;
    exu_x87_fld u_fpu_mem_req_fld (
        .o_req (r_fld)
    );
    exu_x87_fld80 u_fpu_mem_req_fld80 (
        .o_req (r_fld80)
    );
    exu_x87_fild u_fpu_mem_req_fild (
        .o_req (r_fild)
    );
    exu_x87_fild16 u_fpu_mem_req_fild16 (
        .o_req (r_fild16)
    );
    exu_x87_fbld u_fpu_mem_req_fbld (
        .o_req (r_fbld)
    );
    exu_x87_fst u_fpu_mem_req_fst (
        .o_req (r_fst)
    );
    exu_x87_fstp u_fpu_mem_req_fstp (
        .o_req (r_fstp)
    );
    exu_x87_fstp80 u_fpu_mem_req_fstp80 (
        .o_req (r_fstp80)
    );
    exu_x87_fist u_fpu_mem_req_fist (
        .o_req (r_fist)
    );
    exu_x87_fistp u_fpu_mem_req_fistp (
        .o_req (r_fistp)
    );
    exu_x87_fist16 u_fpu_mem_req_fist16 (
        .o_req (r_fist16)
    );
    exu_x87_fistp16 u_fpu_mem_req_fistp16 (
        .o_req (r_fistp16)
    );
    exu_x87_fbstp u_fpu_mem_req_fbstp (
        .o_req (r_fbstp)
    );
    exu_x87_fldcw u_fpu_mem_req_fldcw (
        .o_req (r_fldcw)
    );
    exu_x87_fstcw u_fpu_mem_req_fstcw (
        .o_req (r_fstcw)
    );
    exu_x87_fstsw u_fpu_mem_req_fstsw (
        .o_req (r_fstsw)
    );
    exu_x87_finit u_fpu_mem_req_finit (
        .o_req (r_finit)
    );
    exu_x87_fclex u_fpu_mem_req_fclex (
        .o_req (r_fclex)
    );
    exu_x87_fincstp u_fpu_mem_req_fincstp (
        .o_req (r_fincstp)
    );
    exu_x87_fdecstp u_fpu_mem_req_fdecstp (
        .o_req (r_fdecstp)
    );
    exu_x87_fld_sti u_fpu_mem_req_fld_sti (
        .i_sti (i_sti),
        .o_req (r_fld_sti)
    );
    exu_x87_fwait u_fpu_mem_req_fwait (
        .o_req (r_fwait)
    );
    exu_x87_fnop u_fpu_mem_req_fnop (
        .o_req (r_fnop)
    );

    wire logic bcd_memory_op = i_opcode[10: 8] == 3'd7 && i_opcode[7: 6] != 2'b11;
    wire logic fbld_select = bcd_memory_op && i_opcode[5: 3] == 3'b100;
    wire logic fbstp_select = bcd_memory_op && i_opcode[5: 3] == 3'b110;

    always_comb begin
        o_result = '0;
        case (i_subop)
            `EXE_X87_FLD    : o_result = r_fld;
            `EXE_X87_FLD80  : o_result = r_fld80;
            `EXE_X87_FILD   : o_result = r_fild;
            `EXE_X87_FILD16 : o_result = r_fild16;
            `EXE_X87_FST    : o_result = r_fst;
            `EXE_X87_FSTP   : o_result = r_fstp;
            `EXE_X87_FSTP80 : o_result = r_fstp80;
            `EXE_X87_FIST   : o_result = r_fist;
            `EXE_X87_FISTP  : o_result = r_fistp;
            `EXE_X87_FIST16 : o_result = r_fist16;
            `EXE_X87_FISTP16: o_result = r_fistp16;
            `EXE_X87_FLDCW  : o_result = r_fldcw;
            `EXE_X87_FSTCW  : o_result = r_fstcw;
            `EXE_X87_FSTSW  : o_result = r_fstsw;
            `EXE_X87_FINIT  : o_result = r_finit;
            `EXE_X87_FCLEX  : o_result = r_fclex;
            `EXE_X87_FINCSTP: o_result = r_fincstp;
            `EXE_X87_FDECSTP: o_result = r_fdecstp;
            `EXE_X87_FLD_STI: o_result = r_fld_sti;
            `EXE_X87_FWAIT  : o_result = r_fwait;
            `EXE_X87_FNOP: begin
                if (fbld_select) o_result = r_fbld;
                else if (fbstp_select) o_result = r_fbstp;
                else o_result = r_fnop;
            end
            default: ;
        endcase
    end
endmodule
