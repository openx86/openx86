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
//  File       : exu_x87_arith_decode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the x87_arith_decode execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_x87_arith_decode (
    input  logic [5: 0]        i_subop,
    input  logic [10: 0]       i_opcode,
    input  logic [79: 0]       i_st0,
    input  logic [79: 0]       i_sti,
    input  logic [79: 0]       i_mem,
    input  logic               i_mem_access,
    input  logic [79: 0]       i_st1,
    output exu_x87_arith_req_t o_result
);

    exu_x87_arith_req_t r_fadd;
    exu_x87_arith_req_t r_fadd_sti;
    exu_x87_arith_req_t r_faddp;
    exu_x87_arith_req_t r_fsub;
    exu_x87_arith_req_t r_fsubr;
    exu_x87_arith_req_t r_fsub_sti;
    exu_x87_arith_req_t r_fsubr_sti;
    exu_x87_arith_req_t r_fsubp;
    exu_x87_arith_req_t r_fsubrp;
    exu_x87_arith_req_t r_fmul;
    exu_x87_arith_req_t r_fmul_sti;
    exu_x87_arith_req_t r_fmulp;
    exu_x87_arith_req_t r_fdiv;
    exu_x87_arith_req_t r_fdivr;
    exu_x87_arith_req_t r_fdiv_sti;
    exu_x87_arith_req_t r_fdivr_sti;
    exu_x87_arith_req_t r_fdivp;
    exu_x87_arith_req_t r_fdivrp;
    exu_x87_arith_req_t r_fsqrt;
    exu_x87_arith_req_t r_frndint;
    exu_x87_arith_req_t r_fprem;
    exu_x87_arith_req_t r_fprem1;
    exu_x87_arith_req_t r_fscale;
    exu_x87_fadd u_fpu_arith_req_fadd (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fadd)
    );
    exu_x87_fadd_sti u_fpu_arith_req_fadd_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fadd_sti)
    );
    exu_x87_faddp u_fpu_arith_req_faddp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_faddp)
    );
    exu_x87_fsub u_fpu_arith_req_fsub (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fsub)
    );
    exu_x87_fsubr u_fpu_arith_req_fsubr (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fsubr)
    );
    exu_x87_fsub_sti u_fpu_arith_req_fsub_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fsub_sti)
    );
    exu_x87_fsubr_sti u_fpu_arith_req_fsubr_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fsubr_sti)
    );
    exu_x87_fsubp u_fpu_arith_req_fsubp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fsubp)
    );
    exu_x87_fsubrp u_fpu_arith_req_fsubrp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fsubrp)
    );
    exu_x87_fmul u_fpu_arith_req_fmul (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fmul)
    );
    exu_x87_fmul_sti u_fpu_arith_req_fmul_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fmul_sti)
    );
    exu_x87_fmulp u_fpu_arith_req_fmulp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fmulp)
    );
    exu_x87_fdiv u_fpu_arith_req_fdiv (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fdiv)
    );
    exu_x87_fdivr u_fpu_arith_req_fdivr (
        .i_st0        (i_st0),
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fdivr)
    );
    exu_x87_fdiv_sti u_fpu_arith_req_fdiv_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fdiv_sti)
    );
    exu_x87_fdivr_sti u_fpu_arith_req_fdivr_sti (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fdivr_sti)
    );
    exu_x87_fdivp u_fpu_arith_req_fdivp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fdivp)
    );
    exu_x87_fdivrp u_fpu_arith_req_fdivrp (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_req (r_fdivrp)
    );
    exu_x87_fsqrt u_fpu_arith_req_fsqrt (
        .i_st0 (i_st0),
        .o_req (r_fsqrt)
    );
    exu_x87_frndint u_fpu_arith_req_frndint (
        .i_st0 (i_st0),
        .o_req (r_frndint)
    );
    exu_x87_fprem u_fpu_arith_req_fprem (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (r_fprem)
    );
    exu_x87_fprem1 u_fpu_arith_req_fprem1 (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (r_fprem1)
    );
    exu_x87_fscale u_fpu_arith_req_fscale (
        .i_st0 (i_st0),
        .i_st1 (i_st1),
        .o_req (r_fscale)
    );

    wire logic cond_i_opcode_eq = i_opcode == 11'h1f8;
    wire logic cond_i_opcode_eq_2 = i_opcode == 11'h1f5;
    wire logic cond_i_opcode_eq_3 = i_opcode == 11'h1fd;

    always_comb begin
        o_result = '0;
        case (i_subop)
            `EXE_X87_FADD     : o_result = r_fadd;
            `EXE_X87_FADD_STI : o_result = r_fadd_sti;
            `EXE_X87_FADDP    : o_result = r_faddp;
            `EXE_X87_FSUB     : o_result = r_fsub;
            `EXE_X87_FSUBR    : o_result = r_fsubr;
            `EXE_X87_FSUB_STI : o_result = r_fsub_sti;
            `EXE_X87_FSUBR_STI: o_result = r_fsubr_sti;
            `EXE_X87_FSUBP    : o_result = r_fsubp;
            `EXE_X87_FSUBRP   : o_result = r_fsubrp;
            `EXE_X87_FMUL     : o_result = r_fmul;
            `EXE_X87_FMUL_STI : o_result = r_fmul_sti;
            `EXE_X87_FMULP    : o_result = r_fmulp;
            `EXE_X87_FDIV     : o_result = r_fdiv;
            `EXE_X87_FDIVR    : o_result = r_fdivr;
            `EXE_X87_FDIV_STI : o_result = r_fdiv_sti;
            `EXE_X87_FDIVR_STI: o_result = r_fdivr_sti;
            `EXE_X87_FDIVP    : o_result = r_fdivp;
            `EXE_X87_FDIVRP   : o_result = r_fdivrp;
            `EXE_X87_FSQRT    : o_result = r_fsqrt;
            `EXE_X87_FRNDINT  : o_result = r_frndint;
            `EXE_X87_FNOP: begin
                if (cond_i_opcode_eq) o_result = r_fprem;
                else if (cond_i_opcode_eq_2) o_result = r_fprem1;
                else if (cond_i_opcode_eq_3) o_result = r_fscale;
            end
            default: ;
        endcase
    end
endmodule
