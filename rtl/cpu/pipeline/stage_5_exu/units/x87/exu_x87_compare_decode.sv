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
//  File       : exu_x87_compare_decode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the x87_compare_decode execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_x87_compare_decode (
    input  logic [5: 0]          i_subop,
    input  logic [10: 0]         i_opcode,
    input  logic [79: 0]         i_sti,
    input  logic [79: 0]         i_mem,
    input  logic                 i_mem_access,
    output exu_x87_compare_req_t o_result
);

    exu_x87_compare_req_t r_fcom;
    exu_x87_compare_req_t r_fcomp;
    exu_x87_compare_req_t r_fcompp;
    exu_x87_compare_req_t r_fucom;
    exu_x87_compare_req_t r_fucomp;
    exu_x87_compare_req_t r_fucompp;
    exu_x87_compare_req_t r_fcomi;
    exu_x87_compare_req_t r_fcomip;
    exu_x87_compare_req_t r_fucomi;
    exu_x87_compare_req_t r_fucomip;
    exu_x87_compare_req_t r_ftst;
    exu_x87_fcom u_fpu_compare_req_fcom (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fcom)
    );
    exu_x87_fcomp u_fpu_compare_req_fcomp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fcomp)
    );
    exu_x87_fcompp u_fpu_compare_req_fcompp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fcompp)
    );
    exu_x87_fucom u_fpu_compare_req_fucom (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fucom)
    );
    exu_x87_fucomp u_fpu_compare_req_fucomp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fucomp)
    );
    exu_x87_fucompp u_fpu_compare_req_fucompp (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fucompp)
    );
    exu_x87_fcomi u_fpu_compare_req_fcomi (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fcomi)
    );
    exu_x87_fcomip u_fpu_compare_req_fcomip (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fcomip)
    );
    exu_x87_fucomi u_fpu_compare_req_fucomi (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fucomi)
    );
    exu_x87_fucomip u_fpu_compare_req_fucomip (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (r_fucomip)
    );
    exu_x87_ftst u_fpu_compare_req_ftst (
        .o_req (r_ftst)
    );

    always_comb begin
        o_result = '0;
        case (i_subop)
            `EXE_X87_FCOM   : o_result = r_fcom;
            `EXE_X87_FCOMP  : o_result = r_fcomp;
            `EXE_X87_FCOMPP : o_result = r_fcompp;
            `EXE_X87_FUCOM  : o_result = r_fucom;
            `EXE_X87_FUCOMP : o_result = r_fucomp;
            `EXE_X87_FUCOMPP: o_result = r_fucompp;
            `EXE_X87_FCOMI  : o_result = r_fcomi;
            `EXE_X87_FCOMIP : o_result = r_fcomip;
            `EXE_X87_FUCOMI : o_result = r_fucomi;
            `EXE_X87_FUCOMIP: o_result = r_fucomip;
            `EXE_X87_FTST   : o_result = r_ftst;
            default         : ;
        endcase
    end
endmodule
