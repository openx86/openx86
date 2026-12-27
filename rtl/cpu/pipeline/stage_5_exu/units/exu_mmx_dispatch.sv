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
//  File        : exu_mmx_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Dispatch MMX arithmetic units and select their results
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_mmx_dispatch (
    input  logic [63: 0]  i_mmx_dest_val,
    input  logic [7: 0]   i_mmx_imm8,
    input  logic [63: 0]  i_mmx_src_val,
    input  logic [7: 0]   i_mmx_subop,
    output logic [63: 0]  o_mmx_result
);

    // Mmx
    logic [63: 0] mmx_exec_result_paddb;
    logic [63: 0] mmx_exec_result_paddw;
    logic [63: 0] mmx_exec_result_paddd;
    logic [63: 0] mmx_exec_result_psubb;
    logic [63: 0] mmx_exec_result_psubw;
    logic [63: 0] mmx_exec_result_psubd;
    logic [63: 0] mmx_exec_result_paddsb;
    logic [63: 0] mmx_exec_result_paddsw;
    logic [63: 0] mmx_exec_result_paddusb;
    logic [63: 0] mmx_exec_result_paddusw;
    logic [63: 0] mmx_exec_result_psubsb;
    logic [63: 0] mmx_exec_result_psubsw;
    logic [63: 0] mmx_exec_result_psubusb;
    logic [63: 0] mmx_exec_result_psubusw;
    logic [63: 0] mmx_exec_result_pmullw;
    logic [63: 0] mmx_exec_result_pmulhw;
    logic [63: 0] mmx_exec_result_pmaddwd;
    logic [63: 0] mmx_exec_result_pcmpeqb;
    logic [63: 0] mmx_exec_result_pcmpeqw;
    logic [63: 0] mmx_exec_result_pcmpeqd;
    logic [63: 0] mmx_exec_result_pcmpgtb;
    logic [63: 0] mmx_exec_result_pcmpgtw;
    logic [63: 0] mmx_exec_result_pcmpgtd;
    logic [63: 0] mmx_exec_result_pand;
    logic [63: 0] mmx_exec_result_pandn;
    logic [63: 0] mmx_exec_result_por;
    logic [63: 0] mmx_exec_result_pxor;
    logic [63: 0] mmx_exec_result_psllw;
    logic [63: 0] mmx_exec_result_psllw_imm;
    logic [63: 0] mmx_exec_result_pslld;
    logic [63: 0] mmx_exec_result_pslld_imm;
    logic [63: 0] mmx_exec_result_psllq;
    logic [63: 0] mmx_exec_result_psllq_imm;
    logic [63: 0] mmx_exec_result_psrlw;
    logic [63: 0] mmx_exec_result_psrlw_imm;
    logic [63: 0] mmx_exec_result_psrld;
    logic [63: 0] mmx_exec_result_psrld_imm;
    logic [63: 0] mmx_exec_result_psrlq;
    logic [63: 0] mmx_exec_result_psrlq_imm;
    logic [63: 0] mmx_exec_result_psraw;
    logic [63: 0] mmx_exec_result_psraw_imm;
    logic [63: 0] mmx_exec_result_psrad;
    logic [63: 0] mmx_exec_result_psrad_imm;
    logic [63: 0] mmx_exec_result_packsswb;
    logic [63: 0] mmx_exec_result_packssdw;
    logic [63: 0] mmx_exec_result_packuswb;
    logic [63: 0] mmx_exec_result_punpcklbw;
    logic [63: 0] mmx_exec_result_punpcklwd;
    logic [63: 0] mmx_exec_result_punpckldq;
    logic [63: 0] mmx_exec_result_punpckhbw;
    logic [63: 0] mmx_exec_result_punpckhwd;
    logic [63: 0] mmx_exec_result_punpckhdq;

    exu_mmx_paddb u_mmx_exec_paddb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddb)
    );
    exu_mmx_paddw u_mmx_exec_paddw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddw)
    );
    exu_mmx_paddd u_mmx_exec_paddd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddd)
    );
    exu_mmx_psubb u_mmx_exec_psubb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubb)
    );
    exu_mmx_psubw u_mmx_exec_psubw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubw)
    );
    exu_mmx_psubd u_mmx_exec_psubd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubd)
    );
    exu_mmx_paddsb u_mmx_exec_paddsb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddsb)
    );
    exu_mmx_paddsw u_mmx_exec_paddsw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddsw)
    );
    exu_mmx_paddusb u_mmx_exec_paddusb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddusb)
    );
    exu_mmx_paddusw u_mmx_exec_paddusw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_paddusw)
    );
    exu_mmx_psubsb u_mmx_exec_psubsb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubsb)
    );
    exu_mmx_psubsw u_mmx_exec_psubsw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubsw)
    );
    exu_mmx_psubusb u_mmx_exec_psubusb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubusb)
    );
    exu_mmx_psubusw u_mmx_exec_psubusw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psubusw)
    );
    exu_mmx_pmullw u_mmx_exec_pmullw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pmullw)
    );
    exu_mmx_pmulhw u_mmx_exec_pmulhw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pmulhw)
    );
    exu_mmx_pmaddwd u_mmx_exec_pmaddwd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pmaddwd)
    );
    exu_mmx_pcmpeqb u_mmx_exec_pcmpeqb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqb)
    );
    exu_mmx_pcmpeqw u_mmx_exec_pcmpeqw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqw)
    );
    exu_mmx_pcmpeqd u_mmx_exec_pcmpeqd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqd)
    );
    exu_mmx_pcmpgtb u_mmx_exec_pcmpgtb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtb)
    );
    exu_mmx_pcmpgtw u_mmx_exec_pcmpgtw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtw)
    );
    exu_mmx_pcmpgtd u_mmx_exec_pcmpgtd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtd)
    );
    exu_mmx_pand u_mmx_exec_pand (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pand)
    );
    exu_mmx_pandn u_mmx_exec_pandn (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pandn)
    );
    exu_mmx_por u_mmx_exec_por (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_por)
    );
    exu_mmx_pxor u_mmx_exec_pxor (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pxor)
    );
    exu_mmx_psllw u_mmx_exec_psllw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psllw)
    );
    exu_mmx_psllw_imm u_mmx_exec_psllw_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psllw_imm)
    );
    exu_mmx_pslld u_mmx_exec_pslld (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_pslld)
    );
    exu_mmx_pslld_imm u_mmx_exec_pslld_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_pslld_imm)
    );
    exu_mmx_psllq u_mmx_exec_psllq (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psllq)
    );
    exu_mmx_psllq_imm u_mmx_exec_psllq_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psllq_imm)
    );
    exu_mmx_psrlw u_mmx_exec_psrlw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psrlw)
    );
    exu_mmx_psrlw_imm u_mmx_exec_psrlw_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psrlw_imm)
    );
    exu_mmx_psrld u_mmx_exec_psrld (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psrld)
    );
    exu_mmx_psrld_imm u_mmx_exec_psrld_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psrld_imm)
    );
    exu_mmx_psrlq u_mmx_exec_psrlq (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psrlq)
    );
    exu_mmx_psrlq_imm u_mmx_exec_psrlq_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psrlq_imm)
    );
    exu_mmx_psraw u_mmx_exec_psraw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psraw)
    );
    exu_mmx_psraw_imm u_mmx_exec_psraw_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psraw_imm)
    );
    exu_mmx_psrad u_mmx_exec_psrad (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_psrad)
    );
    exu_mmx_psrad_imm u_mmx_exec_psrad_imm (
        .i_src1   (i_mmx_dest_val),
        .i_imm8   (i_mmx_imm8),
        .o_result (mmx_exec_result_psrad_imm)
    );
    exu_mmx_packsswb u_mmx_exec_packsswb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_packsswb)
    );
    exu_mmx_packssdw u_mmx_exec_packssdw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_packssdw)
    );
    exu_mmx_packuswb u_mmx_exec_packuswb (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_packuswb)
    );
    exu_mmx_punpcklbw u_mmx_exec_punpcklbw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpcklbw)
    );
    exu_mmx_punpcklwd u_mmx_exec_punpcklwd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpcklwd)
    );
    exu_mmx_punpckldq u_mmx_exec_punpckldq (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpckldq)
    );
    exu_mmx_punpckhbw u_mmx_exec_punpckhbw (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpckhbw)
    );
    exu_mmx_punpckhwd u_mmx_exec_punpckhwd (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpckhwd)
    );
    exu_mmx_punpckhdq u_mmx_exec_punpckhdq (
        .i_src1   (i_mmx_dest_val),
        .i_src2   (i_mmx_src_val),
        .o_result (mmx_exec_result_punpckhdq)
    );

    always_comb begin
        o_mmx_result = 64'd0;
        unique case (i_mmx_subop)
            `MMX_OP_PADDB: o_mmx_result = mmx_exec_result_paddb;
            `MMX_OP_PADDW: o_mmx_result = mmx_exec_result_paddw;
            `MMX_OP_PADDD: o_mmx_result = mmx_exec_result_paddd;
            `MMX_OP_PSUBB: o_mmx_result = mmx_exec_result_psubb;
            `MMX_OP_PSUBW: o_mmx_result = mmx_exec_result_psubw;
            `MMX_OP_PSUBD: o_mmx_result = mmx_exec_result_psubd;
            `MMX_OP_PADDSB: o_mmx_result = mmx_exec_result_paddsb;
            `MMX_OP_PADDSW: o_mmx_result = mmx_exec_result_paddsw;
            `MMX_OP_PADDUSB: o_mmx_result = mmx_exec_result_paddusb;
            `MMX_OP_PADDUSW: o_mmx_result = mmx_exec_result_paddusw;
            `MMX_OP_PSUBSB: o_mmx_result = mmx_exec_result_psubsb;
            `MMX_OP_PSUBSW: o_mmx_result = mmx_exec_result_psubsw;
            `MMX_OP_PSUBUSB: o_mmx_result = mmx_exec_result_psubusb;
            `MMX_OP_PSUBUSW: o_mmx_result = mmx_exec_result_psubusw;
            `MMX_OP_PMULLW: o_mmx_result = mmx_exec_result_pmullw;
            `MMX_OP_PMULHW: o_mmx_result = mmx_exec_result_pmulhw;
            `MMX_OP_PMADDWD: o_mmx_result = mmx_exec_result_pmaddwd;
            `MMX_OP_PCMPEQB: o_mmx_result = mmx_exec_result_pcmpeqb;
            `MMX_OP_PCMPEQW: o_mmx_result = mmx_exec_result_pcmpeqw;
            `MMX_OP_PCMPEQD: o_mmx_result = mmx_exec_result_pcmpeqd;
            `MMX_OP_PCMPGTB: o_mmx_result = mmx_exec_result_pcmpgtb;
            `MMX_OP_PCMPGTW: o_mmx_result = mmx_exec_result_pcmpgtw;
            `MMX_OP_PCMPGTD: o_mmx_result = mmx_exec_result_pcmpgtd;
            `MMX_OP_PAND: o_mmx_result = mmx_exec_result_pand;
            `MMX_OP_PANDN: o_mmx_result = mmx_exec_result_pandn;
            `MMX_OP_POR: o_mmx_result = mmx_exec_result_por;
            `MMX_OP_PXOR: o_mmx_result = mmx_exec_result_pxor;
            `MMX_OP_PSLLW: o_mmx_result = mmx_exec_result_psllw;
            `MMX_OP_PSLLW_IMM: o_mmx_result = mmx_exec_result_psllw_imm;
            `MMX_OP_PSLLD: o_mmx_result = mmx_exec_result_pslld;
            `MMX_OP_PSLLD_IMM: o_mmx_result = mmx_exec_result_pslld_imm;
            `MMX_OP_PSLLQ: o_mmx_result = mmx_exec_result_psllq;
            `MMX_OP_PSLLQ_IMM: o_mmx_result = mmx_exec_result_psllq_imm;
            `MMX_OP_PSRLW: o_mmx_result = mmx_exec_result_psrlw;
            `MMX_OP_PSRLW_IMM: o_mmx_result = mmx_exec_result_psrlw_imm;
            `MMX_OP_PSRLD: o_mmx_result = mmx_exec_result_psrld;
            `MMX_OP_PSRLD_IMM: o_mmx_result = mmx_exec_result_psrld_imm;
            `MMX_OP_PSRLQ: o_mmx_result = mmx_exec_result_psrlq;
            `MMX_OP_PSRLQ_IMM: o_mmx_result = mmx_exec_result_psrlq_imm;
            `MMX_OP_PSRAW: o_mmx_result = mmx_exec_result_psraw;
            `MMX_OP_PSRAW_IMM: o_mmx_result = mmx_exec_result_psraw_imm;
            `MMX_OP_PSRAD: o_mmx_result = mmx_exec_result_psrad;
            `MMX_OP_PSRAD_IMM: o_mmx_result = mmx_exec_result_psrad_imm;
            `MMX_OP_PACKSSWB: o_mmx_result = mmx_exec_result_packsswb;
            `MMX_OP_PACKSSDW: o_mmx_result = mmx_exec_result_packssdw;
            `MMX_OP_PACKUSWB: o_mmx_result = mmx_exec_result_packuswb;
            `MMX_OP_PUNPCKLBW: o_mmx_result = mmx_exec_result_punpcklbw;
            `MMX_OP_PUNPCKLWD: o_mmx_result = mmx_exec_result_punpcklwd;
            `MMX_OP_PUNPCKLDQ: o_mmx_result = mmx_exec_result_punpckldq;
            `MMX_OP_PUNPCKHBW: o_mmx_result = mmx_exec_result_punpckhbw;
            `MMX_OP_PUNPCKHWD: o_mmx_result = mmx_exec_result_punpckhwd;
            `MMX_OP_PUNPCKHDQ: o_mmx_result = mmx_exec_result_punpckhdq;
            default: o_mmx_result = 64'd0;
        endcase
    end

endmodule
