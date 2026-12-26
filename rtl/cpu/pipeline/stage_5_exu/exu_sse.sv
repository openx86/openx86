// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_sse.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SSE1 execution unit - packed/scalar single-precision SIMD
// ----------------------------------------------------------------------------
//  Module Overview:
//  Combinational SSE1 execution unit. Implements packed and scalar
//  single-precision arithmetic, moves, logical operations, shuffles,
//  comparisons, conversions, integer SSE operations on MMX registers, and
//  MXCSR/cache-control instructions. Results are returned on dedicated XMM,
//  MMX, GPR, MXCSR, and flag output ports for the EXU writeback path.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_sse (
    input  logic [  7: 0] i_subop,
    input  logic [  7: 0] i_imm8,
    input  logic [127: 0] i_dest,
    input  logic [127: 0] i_src,
    input  logic [ 63: 0] i_mm_src,
    input  logic [ 31: 0] i_gpr_data,
    input  logic [ 31: 0] i_mxcsr,
    input  logic          i_mem_access,
    input  logic          i_is_store,
    output logic [127: 0] o_dest,
    output logic          o_dest_we,
    output logic [ 63: 0] o_mm,
    output logic          o_mm_we,
    output logic          o_gpr_we,
    output logic [ 31: 0] o_gpr_data,
    output logic          o_mxcsr_we,
    output logic [ 31: 0] o_mxcsr,
    output logic          o_flags_we,
    output logic          o_cf,
    output logic          o_pf,
    output logic          o_af,
    output logic          o_zf,
    output logic          o_sf,
    output logic          o_of,
    output logic          o_mem_we,
    output logic [127: 0] o_store_data,
    output logic [  4: 0] o_mem_bytes,
    output logic [  5: 0] o_fp_exceptions
);

    logic [127: 0] dest;
    logic [ 31: 0] lane_a;
    logic [ 31: 0] lane_b;
    logic [ 31: 0] lane_r;
    logic [  7: 0] u8_a;
    logic [  7: 0] u8_b;
    logic [  8: 0] u8_sum;
    logic [ 15: 0] u16_a;
    logic [ 15: 0] u16_b;
    logic [ 16: 0] u16_sum;
    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic [ 31: 0] mul_tmp;
    logic [ 31: 0] sad_sum;
    logic [  7: 0] abs_diff;
    logic          cond;
    logic [  2: 0] cmp_pred;
    logic [ 63: 0] mm_dest;
    logic [ 63: 0] mm_src;
    logic [ 63: 0] mm_res;
    logic [127: 0] xmm_res;
    logic [ 31: 0] gpr_res;
    logic          fp_unord;

    // Functional block: Evaluate an SSE comparison predicate for one 32-bit float lane.
    function automatic logic f_cmp_pred(input logic [2: 0] pred,
                                        input logic [31: 0] a,
                                        input logic [31: 0] b);
        logic eq;
        logic lt;
        logic unord;
        eq    = f_fp32_eq(f_fp32_input(a, i_mxcsr[6]), f_fp32_input(b, i_mxcsr[6]));
        lt    = f_fp32_lt(f_fp32_input(a, i_mxcsr[6]), f_fp32_input(b, i_mxcsr[6]));
        unord = f_fp32_is_nan(a) | f_fp32_is_nan(b);
        unique case (pred)
            3'd0: f_cmp_pred = eq;
            3'd1: f_cmp_pred = lt;
            3'd2: f_cmp_pred = lt | eq;
            3'd3: f_cmp_pred = unord;
            3'd4: f_cmp_pred = ~eq;
            3'd5: f_cmp_pred = ~lt;
            3'd6: f_cmp_pred = ~(lt | eq);
            default: f_cmp_pred = ~unord;
        endcase
    endfunction

    // Aggregate the exception status of the active floating-point lanes.
    always_comb begin
        o_fp_exceptions = 6'd0;
        case (i_subop)
            `SSE_OP_ADDPS, `SSE_OP_SUBPS, `SSE_OP_MULPS, `SSE_OP_DIVPS, `SSE_OP_SQRTPS: begin
                for (int i = 0; i < 4; i++) begin
                    case (i_subop)
                        `SSE_OP_ADDPS:  o_fp_exceptions |= f_fp32_arith_flags(3'd0, i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                        `SSE_OP_SUBPS:  o_fp_exceptions |= f_fp32_arith_flags(3'd1, i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                        `SSE_OP_MULPS:  o_fp_exceptions |= f_fp32_arith_flags(3'd2, i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                        `SSE_OP_DIVPS:  o_fp_exceptions |= f_fp32_arith_flags(3'd3, i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                        default:        o_fp_exceptions |= f_fp32_arith_flags(3'd4, 32'd0, i_src[i*32 +: 32], i_mxcsr);
                    endcase
                end
            end
            `SSE_OP_ADDSS:  o_fp_exceptions = f_fp32_arith_flags(3'd0, i_dest[31: 0], i_src[31: 0], i_mxcsr);
            `SSE_OP_SUBSS:  o_fp_exceptions = f_fp32_arith_flags(3'd1, i_dest[31: 0], i_src[31: 0], i_mxcsr);
            `SSE_OP_MULSS:  o_fp_exceptions = f_fp32_arith_flags(3'd2, i_dest[31: 0], i_src[31: 0], i_mxcsr);
            `SSE_OP_DIVSS:  o_fp_exceptions = f_fp32_arith_flags(3'd3, i_dest[31: 0], i_src[31: 0], i_mxcsr);
            `SSE_OP_SQRTSS: o_fp_exceptions = f_fp32_arith_flags(3'd4, 32'd0, i_src[31: 0], i_mxcsr);
            `SSE_OP_MINPS, `SSE_OP_MAXPS, `SSE_OP_CMPPS: begin
                for (int i = 0; i < 4; i++)
                    o_fp_exceptions |= f_fp32_compare_flags(i_dest[i*32 +: 32], i_src[i*32 +: 32],
                        (i_subop != `SSE_OP_CMPPS) || (i_imm8[0] ^ i_imm8[1]), i_mxcsr[6]);
            end
            `SSE_OP_MINSS, `SSE_OP_MAXSS, `SSE_OP_CMPSS, `SSE_OP_COMISS, `SSE_OP_UCOMISS:
                o_fp_exceptions = f_fp32_compare_flags(i_dest[31: 0], i_src[31: 0],
                    (i_subop == `SSE_OP_COMISS) || (i_subop == `SSE_OP_MINSS) ||
                    (i_subop == `SSE_OP_MAXSS) ||
                    ((i_subop == `SSE_OP_CMPSS) && (i_imm8[0] ^ i_imm8[1])), i_mxcsr[6]);
            `SSE_OP_CVTSS2SI, `SSE_OP_CVTTSS2SI:
                o_fp_exceptions = f_fp32_to_int_flags(i_src[31: 0], i_mxcsr[6]);
            `SSE_OP_CVTPS2PI, `SSE_OP_CVTTPS2PI:
                o_fp_exceptions = f_fp32_to_int_flags(i_src[31: 0], i_mxcsr[6]) |
                                  f_fp32_to_int_flags(i_src[63: 32], i_mxcsr[6]);
            `SSE_OP_CVTSI2SS: o_fp_exceptions = f_int32_to_fp_flags(i_gpr_data);
            `SSE_OP_CVTPI2PS: o_fp_exceptions = f_int32_to_fp_flags(i_mm_src[31: 0]) |
                                               f_int32_to_fp_flags(i_mm_src[63: 32]);
            default: ;
        endcase
    end

    // Functional block: Execute SSE packed/scalar operations and drive XMM, MMX, GPR, MXCSR, and flag writeback.
    always_comb begin
        dest        = i_dest;
        xmm_res     = i_dest;
        mm_dest     = i_dest[63: 0];
        mm_src      = i_mm_src;
        mm_res      = mm_dest;
        gpr_res     = 32'd0;
        o_dest      = i_dest;
        o_dest_we   = 1'b0;
        o_mm        = mm_dest;
        o_mm_we     = 1'b0;
        o_gpr_we    = 1'b0;
        o_gpr_data  = 32'd0;
        o_mxcsr_we  = 1'b0;
        o_mxcsr     = i_mxcsr;
        o_flags_we  = 1'b0;
        o_cf        = 1'b0;
        o_pf        = 1'b0;
        o_af        = 1'b0;
        o_zf        = 1'b0;
        o_sf        = 1'b0;
        o_of        = 1'b0;
        o_mem_we    = 1'b0;
        o_store_data = 128'h0;
        o_mem_bytes = 5'd0;
        lane_a      = 32'd0;
        lane_b      = 32'd0;
        lane_r      = 32'd0;
        u8_a        = 8'd0;
        u8_b        = 8'd0;
        u8_sum      = 9'd0;
        u16_a       = 16'd0;
        u16_b       = 16'd0;
        u16_sum     = 17'd0;
        s16_a       = 16'sd0;
        s16_b       = 16'sd0;
        mul_tmp     = 32'd0;
        sad_sum     = 32'd0;
        abs_diff    = 8'd0;
        cond        = 1'b0;
        cmp_pred    = i_imm8[2: 0];
        fp_unord    = 1'b0;

        unique case (i_subop)
            `SSE_OP_MOVAPS, `SSE_OP_MOVUPS: begin
                if (i_is_store) begin
                    o_store_data = i_dest;
                    o_mem_bytes  = 5'd16;
                    o_mem_we     = 1'b1;
                end else begin
                    xmm_res    = i_src;
                    o_dest_we  = 1'b1;
                end
            end
            `SSE_OP_MOVSS: begin
                if (i_is_store) begin
                    o_store_data = {96'h0, i_dest[31: 0]};
                    o_mem_bytes  = 5'd4;
                    o_mem_we     = 1'b1;
                end else begin
                    if (i_mem_access)
                        xmm_res = {96'h0, i_src[31: 0]};
                    else
                        xmm_res = {i_dest[127: 32], i_src[31: 0]};
                    o_dest_we = 1'b1;
                end
            end
            `SSE_OP_MOVLPS: begin
                if (i_is_store) begin
                    o_store_data = {64'h0, i_dest[63: 0]};
                    o_mem_bytes  = 5'd8;
                    o_mem_we     = 1'b1;
                end else begin
                    xmm_res   = {i_dest[127: 64], i_src[63: 0]};
                    o_dest_we = 1'b1;
                end
            end
            `SSE_OP_MOVHPS: begin
                if (i_is_store) begin
                    o_store_data = {64'h0, i_dest[127: 64]};
                    o_mem_bytes  = 5'd8;
                    o_mem_we     = 1'b1;
                end else begin
                    xmm_res   = {i_src[63: 0], i_dest[63: 0]};
                    o_dest_we = 1'b1;
                end
            end
            `SSE_OP_MOVHLPS: begin
                xmm_res   = {i_dest[127: 64], i_src[127: 64]};
                o_dest_we = 1'b1;
            end
            `SSE_OP_MOVLHPS: begin
                xmm_res   = {i_src[63: 0], i_dest[63: 0]};
                o_dest_we = 1'b1;
            end
            `SSE_OP_MOVNTPS: begin
                o_store_data = i_dest;
                o_mem_bytes  = 5'd16;
                o_mem_we     = 1'b1;
            end
            `SSE_OP_MOVMSKPS: begin
                gpr_res    = {28'h0, i_src[127], i_src[95], i_src[63], i_src[31]};
                o_gpr_we   = 1'b1;
                o_gpr_data = gpr_res;
            end
            `SSE_OP_ADDPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_add(i_dest[i*32 +: 32], i_src[i*32 +: 32], 1'b0, i_mxcsr);
                o_dest_we = 1'b1;
            end
            `SSE_OP_ADDSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_add(i_dest[31: 0], i_src[31: 0], 1'b0, i_mxcsr);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_SUBPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_add(i_dest[i*32 +: 32], i_src[i*32 +: 32], 1'b1, i_mxcsr);
                o_dest_we = 1'b1;
            end
            `SSE_OP_SUBSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_add(i_dest[31: 0], i_src[31: 0], 1'b1, i_mxcsr);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_MULPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_mul(i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                o_dest_we = 1'b1;
            end
            `SSE_OP_MULSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_mul(i_dest[31: 0], i_src[31: 0], i_mxcsr);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_DIVPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_div(i_dest[i*32 +: 32], i_src[i*32 +: 32], i_mxcsr);
                o_dest_we = 1'b1;
            end
            `SSE_OP_DIVSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_div(i_dest[31: 0], i_src[31: 0], i_mxcsr);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_SQRTPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_sqrt(i_src[i*32 +: 32], i_mxcsr);
                o_dest_we = 1'b1;
            end
            `SSE_OP_SQRTSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_sqrt(i_src[31: 0], i_mxcsr);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_RCPPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_rcp(i_src[i*32 +: 32]);
                o_dest_we = 1'b1;
            end
            `SSE_OP_RCPSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_rcp(i_src[31: 0]);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_RSQRTPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_rsqrt(i_src[i*32 +: 32]);
                o_dest_we = 1'b1;
            end
            `SSE_OP_RSQRTSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_rsqrt(i_src[31: 0]);
                o_dest_we  = 1'b1;
            end
            `SSE_OP_MAXPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_max(f_fp32_input(i_dest[i*32 +: 32], i_mxcsr[6]),
                                                      f_fp32_input(i_src[i*32 +: 32], i_mxcsr[6]));
                o_dest_we = 1'b1;
            end
            `SSE_OP_MAXSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_max(f_fp32_input(i_dest[31: 0], i_mxcsr[6]),
                                             f_fp32_input(i_src[31: 0], i_mxcsr[6]));
                o_dest_we  = 1'b1;
            end
            `SSE_OP_MINPS: begin
                for (int i = 0; i < 4; i++)
                    xmm_res[i*32 +: 32] = f_fp32_min(f_fp32_input(i_dest[i*32 +: 32], i_mxcsr[6]),
                                                      f_fp32_input(i_src[i*32 +: 32], i_mxcsr[6]));
                o_dest_we = 1'b1;
            end
            `SSE_OP_MINSS: begin
                xmm_res    = i_dest;
                xmm_res[31: 0] = f_fp32_min(f_fp32_input(i_dest[31: 0], i_mxcsr[6]),
                                             f_fp32_input(i_src[31: 0], i_mxcsr[6]));
                o_dest_we  = 1'b1;
            end
            `SSE_OP_CMPPS: begin
                for (int i = 0; i < 4; i++) begin
                    cond = f_cmp_pred(cmp_pred, i_dest[i*32 +: 32], i_src[i*32 +: 32]);
                    xmm_res[i*32 +: 32] = cond ? 32'hFFFF_FFFF : 32'h0000_0000;
                end
                o_dest_we = 1'b1;
            end
            `SSE_OP_CMPSS: begin
                xmm_res = i_dest;
                cond = f_cmp_pred(cmp_pred, i_dest[31: 0], i_src[31: 0]);
                xmm_res[31: 0] = cond ? 32'hFFFF_FFFF : 32'h0000_0000;
                o_dest_we = 1'b1;
            end
            `SSE_OP_COMISS, `SSE_OP_UCOMISS: begin
                fp_unord = f_fp32_is_nan(i_dest[31: 0]) | f_fp32_is_nan(i_src[31: 0]);
                o_flags_we = 1'b1;
                o_af = 1'b0;
                o_of = 1'b0;
                o_sf = 1'b0;
                if (fp_unord) begin
                    o_zf = 1'b1;
                    o_pf = 1'b1;
                    o_cf = 1'b1;
                end else if (f_fp32_eq(f_fp32_input(i_dest[31: 0], i_mxcsr[6]),
                                      f_fp32_input(i_src[31: 0], i_mxcsr[6]))) begin
                    o_zf = 1'b1;
                    o_pf = 1'b0;
                    o_cf = 1'b0;
                end else if (f_fp32_lt(f_fp32_input(i_dest[31: 0], i_mxcsr[6]),
                                      f_fp32_input(i_src[31: 0], i_mxcsr[6]))) begin
                    o_zf = 1'b0;
                    o_pf = 1'b0;
                    o_cf = 1'b1;
                end else begin
                    o_zf = 1'b0;
                    o_pf = 1'b0;
                    o_cf = 1'b0;
                end
            end
            `SSE_OP_ANDPS:  begin xmm_res = i_dest & i_src; o_dest_we = 1'b1; end
            `SSE_OP_ANDNPS: begin xmm_res = (~i_dest) & i_src; o_dest_we = 1'b1; end
            `SSE_OP_ORPS:   begin xmm_res = i_dest | i_src; o_dest_we = 1'b1; end
            `SSE_OP_XORPS:  begin xmm_res = i_dest ^ i_src; o_dest_we = 1'b1; end
            `SSE_OP_UNPCKLPS: begin
                xmm_res = {i_src[63: 32], i_dest[63: 32], i_src[31: 0], i_dest[31: 0]};
                o_dest_we = 1'b1;
            end
            `SSE_OP_UNPCKHPS: begin
                xmm_res = {i_src[127: 96], i_dest[127: 96], i_src[95: 64], i_dest[95: 64]};
                o_dest_we = 1'b1;
            end
            `SSE_OP_SHUFPS: begin
                xmm_res[31:  0] = i_dest[i_imm8[1: 0]*32 +: 32];
                xmm_res[63: 32] = i_dest[i_imm8[3: 2]*32 +: 32];
                xmm_res[95: 64] = i_src[i_imm8[5: 4]*32 +: 32];
                xmm_res[127: 96] = i_src[i_imm8[7: 6]*32 +: 32];
                o_dest_we = 1'b1;
            end
            `SSE_OP_CVTPI2PS: begin
                xmm_res[31:  0] = f_fp32_from_int(i_mm_src[31: 0], i_mxcsr[14: 13]);
                xmm_res[63: 32] = f_fp32_from_int(i_mm_src[63: 32], i_mxcsr[14: 13]);
                xmm_res[127: 64] = i_dest[127: 64];
                o_dest_we = 1'b1;
            end
            `SSE_OP_CVTSI2SS: begin
                xmm_res = i_dest;
                xmm_res[31: 0] = f_fp32_from_int(i_gpr_data, i_mxcsr[14: 13]);
                o_dest_we = 1'b1;
            end
            `SSE_OP_CVTTPS2PI, `SSE_OP_CVTPS2PI: begin
                mm_res[31:  0] = f_fp32_to_int(f_fp32_input(i_src[31: 0], i_mxcsr[6]),
                    (i_subop == `SSE_OP_CVTTPS2PI) ? 2'b11 : i_mxcsr[14: 13]);
                mm_res[63: 32] = f_fp32_to_int(f_fp32_input(i_src[63: 32], i_mxcsr[6]),
                    (i_subop == `SSE_OP_CVTTPS2PI) ? 2'b11 : i_mxcsr[14: 13]);
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_CVTTSS2SI, `SSE_OP_CVTSS2SI: begin
                gpr_res = f_fp32_to_int(f_fp32_input(i_src[31: 0], i_mxcsr[6]),
                    (i_subop == `SSE_OP_CVTTSS2SI) ? 2'b11 : i_mxcsr[14: 13]);
                o_gpr_we = 1'b1;
                o_gpr_data = gpr_res;
            end
            `SSE_OP_PAVGB: begin
                for (int i = 0; i < 8; i++) begin
                    u8_sum = {1'b0, mm_dest[i*8 +: 8]} + {1'b0, mm_src[i*8 +: 8]} + 9'd1;
                    mm_res[i*8 +: 8] = u8_sum[8: 1];
                end
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PAVGW: begin
                for (int i = 0; i < 4; i++) begin
                    u16_sum = {1'b0, mm_dest[i*16 +: 16]} + {1'b0, mm_src[i*16 +: 16]} + 17'd1;
                    mm_res[i*16 +: 16] = u16_sum[16: 1];
                end
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PEXTRW: begin
                gpr_res = {16'h0, mm_src[i_imm8[1: 0]*16 +: 16]};
                o_gpr_we = 1'b1;
                o_gpr_data = gpr_res;
            end
            `SSE_OP_PINSRW: begin
                mm_res = mm_dest;
                mm_res[i_imm8[1: 0]*16 +: 16] = i_gpr_data[15: 0];
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PMINUB: begin
                for (int i = 0; i < 8; i++)
                    mm_res[i*8 +: 8] = (mm_dest[i*8 +: 8] < mm_src[i*8 +: 8]) ?
                                       mm_dest[i*8 +: 8] : mm_src[i*8 +: 8];
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PMAXUB: begin
                for (int i = 0; i < 8; i++)
                    mm_res[i*8 +: 8] = (mm_dest[i*8 +: 8] > mm_src[i*8 +: 8]) ?
                                       mm_dest[i*8 +: 8] : mm_src[i*8 +: 8];
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PMINSW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(mm_dest[i*16 +: 16]);
                    s16_b = $signed(mm_src[i*16 +: 16]);
                    mm_res[i*16 +: 16] = (s16_a < s16_b) ? mm_dest[i*16 +: 16] : mm_src[i*16 +: 16];
                end
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PMAXSW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(mm_dest[i*16 +: 16]);
                    s16_b = $signed(mm_src[i*16 +: 16]);
                    mm_res[i*16 +: 16] = (s16_a > s16_b) ? mm_dest[i*16 +: 16] : mm_src[i*16 +: 16];
                end
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PMOVMSKB: begin
                gpr_res = {24'h0, mm_src[63], mm_src[55], mm_src[47], mm_src[39],
                           mm_src[31], mm_src[23], mm_src[15], mm_src[7]};
                o_gpr_we = 1'b1;
                o_gpr_data = gpr_res;
            end
            `SSE_OP_PMULHUW: begin
                for (int i = 0; i < 4; i++) begin
                    mul_tmp = mm_dest[i*16 +: 16] * mm_src[i*16 +: 16];
                    mm_res[i*16 +: 16] = mul_tmp[31: 16];
                end
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_PSADBW: begin
                sad_sum = 32'd0;
                for (int i = 0; i < 8; i++) begin
                    if (mm_dest[i*8 +: 8] >= mm_src[i*8 +: 8])
                        abs_diff = mm_dest[i*8 +: 8] - mm_src[i*8 +: 8];
                    else
                        abs_diff = mm_src[i*8 +: 8] - mm_dest[i*8 +: 8];
                    sad_sum = sad_sum + {24'h0, abs_diff};
                end
                mm_res = {48'h0, sad_sum[15: 0]};
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_MASKMOVQ: begin
                for (int i = 0; i < 8; i++)
                    o_store_data[i*8 +: 8] = mm_dest[i*8 +: 8] & mm_src[i*8 +: 8];
                o_mem_bytes = 5'd8;
                o_mem_we = 1'b1;
            end
            `SSE_OP_PSHUFW: begin
                mm_res[15:  0] = mm_src[i_imm8[1: 0]*16 +: 16];
                mm_res[31: 16] = mm_src[i_imm8[3: 2]*16 +: 16];
                mm_res[47: 32] = mm_src[i_imm8[5: 4]*16 +: 16];
                mm_res[63: 48] = mm_src[i_imm8[7: 6]*16 +: 16];
                o_mm = mm_res;
                o_mm_we = 1'b1;
            end
            `SSE_OP_MOVNTQ: begin
                o_store_data = {64'h0, i_dest[63: 0]};
                o_mem_bytes  = 5'd8;
                o_mem_we     = 1'b1;
            end
            `SSE_OP_SFENCE: begin
                o_mem_bytes = 5'd0;
            end
            `SSE_OP_LDMXCSR: begin
                o_mxcsr_we = 1'b1;
                o_mxcsr    = i_src[31: 0];
                o_mem_bytes = 5'd4;
            end
            `SSE_OP_STMXCSR: begin
                o_store_data = {96'h0, i_mxcsr};
                o_mem_bytes  = 5'd4;
                o_mem_we     = 1'b1;
            end
            `SSE_OP_PREFETCHNTA, `SSE_OP_PREFETCHT0, `SSE_OP_PREFETCHT1, `SSE_OP_PREFETCHT2: begin
                o_mem_bytes = 5'd4;
            end
            default: begin
                o_dest = i_dest;
            end
        endcase
        o_dest = xmm_res;
        if (|o_fp_exceptions) begin
            o_mxcsr_we = 1'b1;
            o_mxcsr = i_mxcsr | {26'd0, o_fp_exceptions};
        end
    end

endmodule
