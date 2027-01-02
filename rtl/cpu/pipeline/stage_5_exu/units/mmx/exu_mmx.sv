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
//  File       : exu_mmx.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute and select mmx operations.
// ----------------------------------------------------------------------------
//  Description:
//  Combinational subunits receive the execution operands. The decoded
//  subcode selects the output, with a defined default for unused subcodes.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_mmx (
    input  logic [7: 0]  i_subcode,
    input  logic [63: 0] i_dest,
    input  logic [63: 0] i_src,
    input  logic [7: 0]  i_imm8,
    input  logic         i_store,
    input  logic         i_mem_access,
    input  logic [63: 0] i_mem_data,
    input  logic [63: 0] i_reg_data,
    input  logic [31: 0] i_gpr_data,
    input  logic [63: 0] i_store_data,
    output logic         o_move_rf_we,
    output logic [63: 0] o_move_rf_data,
    output logic [31: 0] o_move_gpr_data,
    output logic [7: 0]  o_emms_tag_mask,
    output logic [63: 0] o_result
);

    logic movd_we, movq_we;
    logic [63: 0] movd_data, movq_data;
    logic [31: 0] movd_gpr, movq_gpr;
    exu_mmx_movd u_movd (
        .i_store      (i_store),
        .i_mem_access (i_mem_access),
        .i_mem_data   (i_mem_data),
        .i_reg_data   (i_reg_data),
        .i_gpr_data   (i_gpr_data),
        .i_store_data (i_store_data),
        .o_rf_we      (movd_we),
        .o_rf_data    (movd_data),
        .o_gpr_data   (movd_gpr)
    );
    exu_mmx_movq u_movq (
        .i_store      (i_store),
        .i_mem_access (i_mem_access),
        .i_mem_data   (i_mem_data),
        .i_reg_data   (i_reg_data),
        .i_gpr_data   (i_gpr_data),
        .i_store_data (i_store_data),
        .o_rf_we      (movq_we),
        .o_rf_data    (movq_data),
        .o_gpr_data   (movq_gpr)
    );
    exu_mmx_emms u_emms (
        .o_tag_mask (o_emms_tag_mask)
    );
    always_comb begin
        o_move_rf_we    = 1'b0;
        o_move_rf_data  = 64'd0;
        o_move_gpr_data = 32'd0;
        case (i_subcode)
            `MMX_OP_MOVD: begin
                o_move_rf_we    = movd_we;
                o_move_rf_data  = movd_data;
                o_move_gpr_data = movd_gpr;
            end
            `MMX_OP_MOVQ: begin
                o_move_rf_we    = movq_we;
                o_move_rf_data  = movq_data;
                o_move_gpr_data = movq_gpr;
            end
            default: ;
        endcase
    end
    logic [63: 0] r_paddb;
    logic [63: 0] r_paddw;
    logic [63: 0] r_paddd;
    logic [63: 0] r_psubb;
    logic [63: 0] r_psubw;
    logic [63: 0] r_psubd;
    logic [63: 0] r_paddsb;
    logic [63: 0] r_paddsw;
    logic [63: 0] r_paddusb;
    logic [63: 0] r_paddusw;
    logic [63: 0] r_psubsb;
    logic [63: 0] r_psubsw;
    logic [63: 0] r_psubusb;
    logic [63: 0] r_psubusw;
    logic [63: 0] r_pmullw;
    logic [63: 0] r_pmulhw;
    logic [63: 0] r_pmaddwd;
    logic [63: 0] r_pcmpeqb;
    logic [63: 0] r_pcmpeqw;
    logic [63: 0] r_pcmpeqd;
    logic [63: 0] r_pcmpgtb;
    logic [63: 0] r_pcmpgtw;
    logic [63: 0] r_pcmpgtd;
    logic [63: 0] r_pand;
    logic [63: 0] r_pandn;
    logic [63: 0] r_por;
    logic [63: 0] r_pxor;
    logic [63: 0] r_psllw;
    logic [63: 0] r_psllw_imm;
    logic [63: 0] r_pslld;
    logic [63: 0] r_pslld_imm;
    logic [63: 0] r_psllq;
    logic [63: 0] r_psllq_imm;
    logic [63: 0] r_psrlw;
    logic [63: 0] r_psrlw_imm;
    logic [63: 0] r_psrld;
    logic [63: 0] r_psrld_imm;
    logic [63: 0] r_psrlq;
    logic [63: 0] r_psrlq_imm;
    logic [63: 0] r_psraw;
    logic [63: 0] r_psraw_imm;
    logic [63: 0] r_psrad;
    logic [63: 0] r_psrad_imm;
    logic [63: 0] r_packsswb;
    logic [63: 0] r_packssdw;
    logic [63: 0] r_packuswb;
    logic [63: 0] r_punpcklbw;
    logic [63: 0] r_punpcklwd;
    logic [63: 0] r_punpckldq;
    logic [63: 0] r_punpckhbw;
    logic [63: 0] r_punpckhwd;
    logic [63: 0] r_punpckhdq;
    exu_mmx_paddb u_mmx_exec_paddb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddb)
    );
    exu_mmx_paddw u_mmx_exec_paddw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddw)
    );
    exu_mmx_paddd u_mmx_exec_paddd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddd)
    );
    exu_mmx_psubb u_mmx_exec_psubb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubb)
    );
    exu_mmx_psubw u_mmx_exec_psubw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubw)
    );
    exu_mmx_psubd u_mmx_exec_psubd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubd)
    );
    exu_mmx_paddsb u_mmx_exec_paddsb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddsb)
    );
    exu_mmx_paddsw u_mmx_exec_paddsw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddsw)
    );
    exu_mmx_paddusb u_mmx_exec_paddusb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddusb)
    );
    exu_mmx_paddusw u_mmx_exec_paddusw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_paddusw)
    );
    exu_mmx_psubsb u_mmx_exec_psubsb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubsb)
    );
    exu_mmx_psubsw u_mmx_exec_psubsw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubsw)
    );
    exu_mmx_psubusb u_mmx_exec_psubusb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubusb)
    );
    exu_mmx_psubusw u_mmx_exec_psubusw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psubusw)
    );
    exu_mmx_pmullw u_mmx_exec_pmullw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pmullw)
    );
    exu_mmx_pmulhw u_mmx_exec_pmulhw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pmulhw)
    );
    exu_mmx_pmaddwd u_mmx_exec_pmaddwd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pmaddwd)
    );
    exu_mmx_pcmpeqb u_mmx_exec_pcmpeqb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpeqb)
    );
    exu_mmx_pcmpeqw u_mmx_exec_pcmpeqw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpeqw)
    );
    exu_mmx_pcmpeqd u_mmx_exec_pcmpeqd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpeqd)
    );
    exu_mmx_pcmpgtb u_mmx_exec_pcmpgtb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpgtb)
    );
    exu_mmx_pcmpgtw u_mmx_exec_pcmpgtw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpgtw)
    );
    exu_mmx_pcmpgtd u_mmx_exec_pcmpgtd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pcmpgtd)
    );
    exu_mmx_pand u_mmx_exec_pand (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pand)
    );
    exu_mmx_pandn u_mmx_exec_pandn (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pandn)
    );
    exu_mmx_por u_mmx_exec_por (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_por)
    );
    exu_mmx_pxor u_mmx_exec_pxor (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pxor)
    );
    exu_mmx_psllw u_mmx_exec_psllw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psllw)
    );
    exu_mmx_psllw_imm u_mmx_exec_psllw_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psllw_imm)
    );
    exu_mmx_pslld u_mmx_exec_pslld (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_pslld)
    );
    exu_mmx_pslld_imm u_mmx_exec_pslld_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_pslld_imm)
    );
    exu_mmx_psllq u_mmx_exec_psllq (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psllq)
    );
    exu_mmx_psllq_imm u_mmx_exec_psllq_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psllq_imm)
    );
    exu_mmx_psrlw u_mmx_exec_psrlw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psrlw)
    );
    exu_mmx_psrlw_imm u_mmx_exec_psrlw_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psrlw_imm)
    );
    exu_mmx_psrld u_mmx_exec_psrld (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psrld)
    );
    exu_mmx_psrld_imm u_mmx_exec_psrld_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psrld_imm)
    );
    exu_mmx_psrlq u_mmx_exec_psrlq (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psrlq)
    );
    exu_mmx_psrlq_imm u_mmx_exec_psrlq_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psrlq_imm)
    );
    exu_mmx_psraw u_mmx_exec_psraw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psraw)
    );
    exu_mmx_psraw_imm u_mmx_exec_psraw_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psraw_imm)
    );
    exu_mmx_psrad u_mmx_exec_psrad (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_psrad)
    );
    exu_mmx_psrad_imm u_mmx_exec_psrad_imm (
        .i_src1   (i_dest),
        .i_imm8   (i_imm8),
        .o_result (r_psrad_imm)
    );
    exu_mmx_packsswb u_mmx_exec_packsswb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_packsswb)
    );
    exu_mmx_packssdw u_mmx_exec_packssdw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_packssdw)
    );
    exu_mmx_packuswb u_mmx_exec_packuswb (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_packuswb)
    );
    exu_mmx_punpcklbw u_mmx_exec_punpcklbw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpcklbw)
    );
    exu_mmx_punpcklwd u_mmx_exec_punpcklwd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpcklwd)
    );
    exu_mmx_punpckldq u_mmx_exec_punpckldq (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpckldq)
    );
    exu_mmx_punpckhbw u_mmx_exec_punpckhbw (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpckhbw)
    );
    exu_mmx_punpckhwd u_mmx_exec_punpckhwd (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpckhwd)
    );
    exu_mmx_punpckhdq u_mmx_exec_punpckhdq (
        .i_src1   (i_dest),
        .i_src2   (i_src),
        .o_result (r_punpckhdq)
    );

    always_comb begin
        o_result = 64'd0;
        case (i_subcode)
            `MMX_OP_PADDB    : o_result = r_paddb;
            `MMX_OP_PADDW    : o_result = r_paddw;
            `MMX_OP_PADDD    : o_result = r_paddd;
            `MMX_OP_PSUBB    : o_result = r_psubb;
            `MMX_OP_PSUBW    : o_result = r_psubw;
            `MMX_OP_PSUBD    : o_result = r_psubd;
            `MMX_OP_PADDSB   : o_result = r_paddsb;
            `MMX_OP_PADDSW   : o_result = r_paddsw;
            `MMX_OP_PADDUSB  : o_result = r_paddusb;
            `MMX_OP_PADDUSW  : o_result = r_paddusw;
            `MMX_OP_PSUBSB   : o_result = r_psubsb;
            `MMX_OP_PSUBSW   : o_result = r_psubsw;
            `MMX_OP_PSUBUSB  : o_result = r_psubusb;
            `MMX_OP_PSUBUSW  : o_result = r_psubusw;
            `MMX_OP_PMULLW   : o_result = r_pmullw;
            `MMX_OP_PMULHW   : o_result = r_pmulhw;
            `MMX_OP_PMADDWD  : o_result = r_pmaddwd;
            `MMX_OP_PCMPEQB  : o_result = r_pcmpeqb;
            `MMX_OP_PCMPEQW  : o_result = r_pcmpeqw;
            `MMX_OP_PCMPEQD  : o_result = r_pcmpeqd;
            `MMX_OP_PCMPGTB  : o_result = r_pcmpgtb;
            `MMX_OP_PCMPGTW  : o_result = r_pcmpgtw;
            `MMX_OP_PCMPGTD  : o_result = r_pcmpgtd;
            `MMX_OP_PAND     : o_result = r_pand;
            `MMX_OP_PANDN    : o_result = r_pandn;
            `MMX_OP_POR      : o_result = r_por;
            `MMX_OP_PXOR     : o_result = r_pxor;
            `MMX_OP_PSLLW    : o_result = r_psllw;
            `MMX_OP_PSLLW_IMM: o_result = r_psllw_imm;
            `MMX_OP_PSLLD    : o_result = r_pslld;
            `MMX_OP_PSLLD_IMM: o_result = r_pslld_imm;
            `MMX_OP_PSLLQ    : o_result = r_psllq;
            `MMX_OP_PSLLQ_IMM: o_result = r_psllq_imm;
            `MMX_OP_PSRLW    : o_result = r_psrlw;
            `MMX_OP_PSRLW_IMM: o_result = r_psrlw_imm;
            `MMX_OP_PSRLD    : o_result = r_psrld;
            `MMX_OP_PSRLD_IMM: o_result = r_psrld_imm;
            `MMX_OP_PSRLQ    : o_result = r_psrlq;
            `MMX_OP_PSRLQ_IMM: o_result = r_psrlq_imm;
            `MMX_OP_PSRAW    : o_result = r_psraw;
            `MMX_OP_PSRAW_IMM: o_result = r_psraw_imm;
            `MMX_OP_PSRAD    : o_result = r_psrad;
            `MMX_OP_PSRAD_IMM: o_result = r_psrad_imm;
            `MMX_OP_PACKSSWB : o_result = r_packsswb;
            `MMX_OP_PACKSSDW : o_result = r_packssdw;
            `MMX_OP_PACKUSWB : o_result = r_packuswb;
            `MMX_OP_PUNPCKLBW: o_result = r_punpcklbw;
            `MMX_OP_PUNPCKLWD: o_result = r_punpcklwd;
            `MMX_OP_PUNPCKLDQ: o_result = r_punpckldq;
            `MMX_OP_PUNPCKHBW: o_result = r_punpckhbw;
            `MMX_OP_PUNPCKHWD: o_result = r_punpckhwd;
            `MMX_OP_PUNPCKHDQ: o_result = r_punpckhdq;
            default          : ;
        endcase
    end
endmodule
