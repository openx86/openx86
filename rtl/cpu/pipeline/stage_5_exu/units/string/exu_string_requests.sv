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
//  File       : exu_string_requests.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the string_requests execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_string_req.h.sv"

module exu_string_requests (
    input  logic [2: 0]     i_kind,
    input  logic            i_hold,
    input  logic            i_phase,
    input  logic            i_suppress,
    input  logic            i_done,
    input  logic [31: 0]    i_src_addr,
    input  logic [31: 0]    i_si,
    input  logic [31: 0]    i_di,
    input  logic [31: 0]    i_data,
    input  logic [31: 0]    i_src2,
    input  logic [1: 0]     i_size,
    input  logic [15: 0]    i_port,
    input  logic [31: 0]    i_src1,
    output exu_string_req_t o_result
);

    exu_string_req_t r_string_req_req_movs;
    exu_string_req_t r_string_req_req_stos;
    exu_string_req_t r_string_req_req_lods;
    exu_string_req_t r_string_req_req_cmps;
    exu_string_req_t r_string_req_req_scas;
    exu_string_req_t r_string_req_req_ins;
    exu_string_req_t r_string_req_req_outs;
    exu_string_movs u_string_req_movs (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_di       (i_di),
        .i_data     (i_data),
        .o_req      (r_string_req_req_movs)
    );
    exu_string_stos u_string_req_stos (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_di       (i_di),
        .i_data     (i_data),
        .i_src2     (i_src2),
        .i_size     (i_size),
        .o_req      (r_string_req_req_stos)
    );
    exu_string_lods u_string_req_lods (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .o_req      (r_string_req_req_lods)
    );
    exu_string_cmps u_string_req_cmps (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_di       (i_di),
        .o_req      (r_string_req_req_cmps)
    );
    exu_string_scas u_string_req_scas (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_di       (i_di),
        .o_req      (r_string_req_req_scas)
    );
    exu_string_ins u_string_req_ins (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_di       (i_di),
        .i_port     (i_port),
        .i_data     (i_data),
        .i_src1     (i_src1),
        .o_req      (r_string_req_req_ins)
    );
    exu_string_outs u_string_req_outs (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_port     (i_port),
        .i_data     (i_data),
        .o_req      (r_string_req_req_outs)
    );

    always_comb begin
        case (i_kind)
            `STRING_KIND_MOVS: o_result = r_string_req_req_movs;
            `STRING_KIND_STOS: o_result = r_string_req_req_stos;
            `STRING_KIND_LODS: o_result = r_string_req_req_lods;
            `STRING_KIND_CMPS: o_result = r_string_req_req_cmps;
            `STRING_KIND_SCAS: o_result = r_string_req_req_scas;
            `STRING_KIND_INS : o_result = r_string_req_req_ins;
            default          : o_result = r_string_req_req_outs;
        endcase
    end
endmodule
