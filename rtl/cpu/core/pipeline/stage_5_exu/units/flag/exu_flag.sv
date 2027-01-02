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
//  File       : exu_flag.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute and select flag operations.
// ----------------------------------------------------------------------------
//  Description:
//  Combinational subunits receive the execution operands. The decoded
//  subcode selects the output, with a defined default for unused subcodes.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_flag (
    input  logic [7: 0]  i_subcode,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    input  logic [31: 0] i_src1_data,
    output exu_result_t  o_result,
    output logic [31: 0] o_lahf,
    output exu_result_t  o_sahf
);

    exu_result_t r_clc;
    exu_result_t r_stc;
    exu_result_t r_cmc;
    exu_result_t r_cld;
    exu_result_t r_std;
    exu_result_t r_cli;
    exu_result_t r_sti;
    logic [31: 0] r_lahf_result;
    exu_result_t r_sahf_result;
    exu_flag_clc u_flag_exec_u_exu_flag_clc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_clc)
    );
    exu_flag_stc u_flag_exec_u_exu_flag_stc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_stc)
    );
    exu_flag_cmc u_flag_exec_u_exu_flag_cmc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_cmc)
    );
    exu_flag_cld u_flag_exec_u_exu_flag_cld (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_cld)
    );
    exu_flag_std u_flag_exec_u_exu_flag_std (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_std)
    );
    exu_flag_cli u_flag_exec_u_exu_flag_cli (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_cli)
    );
    exu_flag_sti u_flag_exec_u_exu_flag_sti (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (r_sti)
    );
    exu_flag_lahf u_lahf (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .o_result (r_lahf_result)
    );
    exu_flag_sahf u_sahf (
        .i_src    (i_src1_data),
        .i_of     (i_of),
        .o_result (r_sahf_result)
    );

    always_comb begin
        o_result = '{cf: i_cf, pf: i_pf, af: i_af, zf: i_zf, sf: i_sf, of: i_of, default: '0};
        case (i_subcode)
            8'h01  : o_result = r_clc;
            8'h02  : o_result = r_stc;
            8'h03  : o_result = r_cmc;
            8'h04  : o_result = r_cld;
            8'h05  : o_result = r_std;
            8'h06  : o_result = r_cli;
            8'h07  : o_result = r_sti;
            default: ;
        endcase
    end
    assign o_lahf = r_lahf_result;
    assign o_sahf = r_sahf_result;
endmodule
