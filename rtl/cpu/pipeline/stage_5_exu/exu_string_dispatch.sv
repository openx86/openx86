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
//  File        : exu_string_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select string memory requests
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_string_req.h.sv"

module exu_string_dispatch (
    input  logic            [ 2: 0] i_kind,
    input  logic                    i_hold,
    input  logic                    i_phase,
    input  logic                    i_suppress,
    input  logic                    i_done,
    input  logic            [31: 0] i_src_addr,
    input  logic            [31: 0] i_si,
    input  logic            [31: 0] i_di,
    input  logic            [15: 0] i_port,
    input  logic            [31: 0] i_data,
    input  logic            [31: 0] i_src1,
    input  logic            [31: 0] i_src2,
    input  logic            [ 1: 0] i_size,
    output exu_string_req_t         o_req
);

    exu_string_req_t req_movs;
    exu_string_req_t req_stos;
    exu_string_req_t req_lods;
    exu_string_req_t req_cmps;
    exu_string_req_t req_scas;
    exu_string_req_t req_ins;
    exu_string_req_t req_outs;

    exu_string_movs u_movs (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_di       (i_di),
        .i_data     (i_data),
        .o_req      (req_movs)
    );
    exu_string_stos u_stos (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_di       (i_di),
        .i_data     (i_data),
        .i_src2     (i_src2),
        .i_size     (i_size),
        .o_req      (req_stos)
    );
    exu_string_lods u_lods (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .o_req      (req_lods)
    );
    exu_string_cmps u_cmps (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_di       (i_di),
        .o_req      (req_cmps)
    );
    exu_string_scas u_scas (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_di       (i_di),
        .o_req      (req_scas)
    );
    exu_string_ins u_ins (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_di       (i_di),
        .i_port     (i_port),
        .i_data     (i_data),
        .i_src1     (i_src1),
        .o_req      (req_ins)
    );
    exu_string_outs u_outs (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_si       (i_si),
        .i_port     (i_port),
        .i_data     (i_data),
        .o_req      (req_outs)
    );

    always_comb begin
        case (i_kind)
            `STRING_KIND_MOVS: o_req = req_movs;
            `STRING_KIND_STOS: o_req = req_stos;
            `STRING_KIND_LODS: o_req = req_lods;
            `STRING_KIND_CMPS: o_req = req_cmps;
            `STRING_KIND_SCAS: o_req = req_scas;
            `STRING_KIND_INS: o_req = req_ins;
            default: o_req = req_outs;
        endcase
    end

endmodule
