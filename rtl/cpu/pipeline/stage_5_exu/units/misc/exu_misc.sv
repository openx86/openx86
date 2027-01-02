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
//  File       : exu_misc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute and select misc operations.
// ----------------------------------------------------------------------------
//  Description:
//  Combinational subunits receive the execution operands. The decoded
//  subcode selects the output, with a defined default for unused subcodes.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_misc (
    input  logic [7: 0]  i_subcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_cpuid_eax,
    input  logic [1: 0]  i_mem_size,
    input  logic         i_af,
    input  logic         i_cf,
    output exu_result_t  o_result
);

    exu_result_t r_bswap;
    exu_result_t r_cpuid;
    exu_result_t r_cbw;
    exu_result_t r_cwde;
    exu_result_t r_cdq;
    exu_result_t r_aaa;
    exu_result_t r_aas;
    exu_result_t r_daa;
    exu_result_t r_das;
    exu_result_t r_aam;
    exu_result_t r_aad;
    exu_misc_bswap u_misc_exec_u_exu_misc_bswap (
        .i_src1_data (i_src1_data),
        .o_result    (r_bswap)
    );
    exu_misc_cpuid u_misc_exec_u_exu_misc_cpuid (
        .i_cpuid_eax (i_cpuid_eax),
        .o_result    (r_cpuid)
    );
    exu_misc_cbw u_misc_exec_u_exu_misc_cbw (
        .i_src1_data (i_src1_data),
        .o_result    (r_cbw)
    );
    exu_misc_cwde u_misc_exec_u_exu_misc_cwde (
        .i_src1_data (i_src1_data),
        .o_result    (r_cwde)
    );
    exu_misc_cdq u_misc_exec_u_exu_misc_cdq (
        .i_src1_data (i_src1_data),
        .i_mem_size  (i_mem_size),
        .o_result    (r_cdq)
    );
    exu_misc_aaa u_misc_exec_u_exu_misc_aaa (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .o_result    (r_aaa)
    );
    exu_misc_aas u_misc_exec_u_exu_misc_aas (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .o_result    (r_aas)
    );
    exu_misc_daa u_misc_exec_u_exu_misc_daa (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (r_daa)
    );
    exu_misc_das u_misc_exec_u_exu_misc_das (
        .i_src1_data (i_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (r_das)
    );
    exu_misc_aam u_misc_exec_u_exu_misc_aam (
        .i_src1_data (i_src1_data),
        .o_result    (r_aam)
    );
    exu_misc_aad u_misc_exec_u_exu_misc_aad (
        .i_src1_data (i_src1_data),
        .o_result    (r_aad)
    );

    always_comb begin
        o_result = '0;
        case (i_subcode)
            `MISC_SUB_BSWAP: o_result = r_bswap;
            `MISC_SUB_CPUID: o_result = r_cpuid;
            `MISC_SUB_CBW  : o_result = r_cbw;
            `MISC_SUB_CWDE : o_result = r_cwde;
            `MISC_SUB_CDQ  : o_result = r_cdq;
            `MISC_SUB_AAA  : o_result = r_aaa;
            `MISC_SUB_AAS  : o_result = r_aas;
            `MISC_SUB_DAA  : o_result = r_daa;
            `MISC_SUB_DAS  : o_result = r_das;
            `MISC_SUB_AAM  : o_result = r_aam;
            `MISC_SUB_AAD  : o_result = r_aad;
            default        : ;
        endcase
    end
endmodule
