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
//  File       : exu_x87_trans_special.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the x87_trans_special execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_x87_trans_special (
    input  logic [3: 0]            i_op,
    input  logic [79: 0]           i_a,
    input  logic [79: 0]           i_b,
    input  logic signed [31: 0]    i_exp,
    input  logic [63: 0]           i_sig,
    input  logic [1: 0]            i_round,
    output exu_x87_trans_special_t o_result
);

    exu_x87_trans_special_t r_trans_result_f2xm1;
    exu_x87_trans_special_t r_trans_result_fyl2x;
    exu_x87_trans_special_t r_trans_result_fptan;
    exu_x87_trans_special_t r_trans_result_fpatan;
    exu_x87_trans_special_t r_trans_result_fyl2xp1;
    exu_x87_trans_special_t r_trans_result_fsincos;
    exu_x87_trans_special_t r_trans_result_fsin;
    exu_x87_trans_special_t r_trans_result_fcos;
    exu_x87_f2xm1 u_trans_f2xm1 (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_f2xm1)
    );
    exu_x87_fyl2x u_trans_fyl2x (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fyl2x)
    );
    exu_x87_fptan u_trans_fptan (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fptan)
    );
    exu_x87_fpatan u_trans_fpatan (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fpatan)
    );
    exu_x87_fyl2xp1 u_trans_fyl2xp1 (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fyl2xp1)
    );
    exu_x87_fsincos u_trans_fsincos (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fsincos)
    );
    exu_x87_fsin u_trans_fsin (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fsin)
    );
    exu_x87_fcos u_trans_fcos (
        .i_a       (i_a),
        .i_b       (i_b),
        .i_exp     (i_exp),
        .i_sig     (i_sig),
        .i_round   (i_round),
        .o_special (r_trans_result_fcos)
    );

    always_comb begin
        o_result          = '0;
        o_result.special  = 1'b1;
        o_result.result   = 80'hffff_c000_0000_0000_0000;
        o_result.aux      = 80'h3fff_8000_0000_0000_0000;
        o_result.flags[0] = 1'b1;
        case (i_op)
            4'h0   : o_result = r_trans_result_f2xm1;
            4'h1   : o_result = r_trans_result_fyl2x;
            4'h2   : o_result = r_trans_result_fptan;
            4'h3   : o_result = r_trans_result_fpatan;
            4'h9   : o_result = r_trans_result_fyl2xp1;
            4'hb   : o_result = r_trans_result_fsincos;
            4'he   : o_result = r_trans_result_fsin;
            4'hf   : o_result = r_trans_result_fcos;
            default: ;
        endcase
    end
endmodule
