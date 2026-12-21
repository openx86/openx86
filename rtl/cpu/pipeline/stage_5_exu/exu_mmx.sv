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
//  File        : exu_mmx.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : MMX execution unit - packed integer SIMD datapath
// ----------------------------------------------------------------------------
//  Module Overview:
//  Combinational MMX execution unit implementing the full Pentium II MMX
//  integer instruction set (packed add/subtract with and without saturation,
//  multiply, compare, logical, shift, pack/unpack, and state control) on
//  64-bit MMX operands selected by the uop sub-opcode.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_mmx (
    input  logic [ 7: 0] i_subop,
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    input  logic [ 7: 0] i_imm8,
    output logic [63: 0] o_result
);

    logic [63: 0] result;
    logic [ 7: 0] shamt;
    logic [ 8: 0] u8_sum;
    logic [ 8: 0] u8_diff;
    logic [16: 0] u16_sum;
    logic [16: 0] u16_diff;
    logic signed [ 7: 0] s8_a;
    logic signed [ 7: 0] s8_b;
    logic signed [ 8: 0] s8_sum;
    logic signed [ 8: 0] s8_diff;
    logic signed [15: 0] s16_a;
    logic signed [15: 0] s16_b;
    logic signed [16: 0] s16_sum;
    logic signed [16: 0] s16_diff;
    logic signed [31: 0] s32_a;
    logic signed [31: 0] s32_b;
    logic signed [31: 0] pmadd_tmp;
    logic signed [32: 0] pmadd_acc;
    logic [31: 0] mul_tmp;
    logic [15: 0] sh16;
    logic [31: 0] sh32;
    logic [63: 0] sh64;
    logic [ 7: 0] pack8;
    logic [15: 0] pack16;

    // Functional block: Saturate a signed 33-bit intermediate to an 8-bit signed result.
    function automatic logic [ 7: 0] f_sat_s8(input logic signed [32: 0] val);
        if (val > 33'sd127)
            f_sat_s8 = 8'h7F;
        else if (val < -33'sd128)
            f_sat_s8 = 8'h80;
        else
            f_sat_s8 = val[ 7: 0];
    endfunction

    // Functional block: Saturate a signed 33-bit intermediate to a 16-bit signed result.
    function automatic logic [15: 0] f_sat_s16(input logic signed [32: 0] val);
        if (val > 33'sd32767)
            f_sat_s16 = 16'h7FFF;
        else if (val < -33'sd32768)
            f_sat_s16 = 16'h8000;
        else
            f_sat_s16 = val[15: 0];
    endfunction

    // Functional block: Saturate an unsigned 9-bit intermediate to an 8-bit unsigned result.
    function automatic logic [ 7: 0] f_sat_us8(input logic [ 8: 0] val);
        if (val[8])
            f_sat_us8 = 8'hFF;
        else
            f_sat_us8 = val[7: 0];
    endfunction

    // Functional block: Saturate an unsigned 17-bit intermediate to a 16-bit unsigned result.
    function automatic logic [15: 0] f_sat_us16(input logic [16: 0] val);
        if (val[16])
            f_sat_us16 = 16'hFFFF;
        else
            f_sat_us16 = val[15: 0];
    endfunction

    // Functional block: Execute MMX arithmetic, logical, and shift suboperations across byte, word, and dword lanes.
    always_comb begin
        result    = 64'd0;
        shamt     = i_imm8;
        u8_sum    = 9'd0;
        u8_diff   = 9'd0;
        u16_sum   = 17'd0;
        u16_diff  = 17'd0;
        s8_a      = 8'sd0;
        s8_b      = 8'sd0;
        s8_sum    = 9'sd0;
        s8_diff   = 9'sd0;
        s16_a     = 16'sd0;
        s16_b     = 16'sd0;
        s16_sum   = 17'sd0;
        s16_diff  = 17'sd0;
        s32_a     = 32'sd0;
        s32_b     = 32'sd0;
        pmadd_tmp = 32'sd0;
        pmadd_acc = 33'sd0;
        mul_tmp   = 32'd0;
        sh16      = 16'd0;
        sh32      = 32'd0;
        sh64      = 64'd0;
        pack8     = 8'd0;
        pack16    = 16'd0;

        unique case (i_subop)
            `MMX_OP_PADDB: begin
                for (int i = 0; i < 8; i++)
                    result[i*8 +: 8] = i_src1[i*8 +: 8] + i_src2[i*8 +: 8];
            end
            `MMX_OP_PADDW: begin
                for (int i = 0; i < 4; i++)
                    result[i*16 +: 16] = i_src1[i*16 +: 16] + i_src2[i*16 +: 16];
            end
            `MMX_OP_PADDD: begin
                for (int i = 0; i < 2; i++)
                    result[i*32 +: 32] = i_src1[i*32 +: 32] + i_src2[i*32 +: 32];
            end
            `MMX_OP_PADDQ: begin
                result = i_src1 + i_src2;
            end
            `MMX_OP_PSUBB: begin
                for (int i = 0; i < 8; i++)
                    result[i*8 +: 8] = i_src1[i*8 +: 8] - i_src2[i*8 +: 8];
            end
            `MMX_OP_PSUBW: begin
                for (int i = 0; i < 4; i++)
                    result[i*16 +: 16] = i_src1[i*16 +: 16] - i_src2[i*16 +: 16];
            end
            `MMX_OP_PSUBD: begin
                for (int i = 0; i < 2; i++)
                    result[i*32 +: 32] = i_src1[i*32 +: 32] - i_src2[i*32 +: 32];
            end
            `MMX_OP_PSUBQ: begin
                result = i_src1 - i_src2;
            end
            `MMX_OP_PADDSB: begin
                for (int i = 0; i < 8; i++) begin
                    s8_a   = $signed(i_src1[i*8 +: 8]);
                    s8_b   = $signed(i_src2[i*8 +: 8]);
                    s8_sum = s8_a + s8_b;
                    result[i*8 +: 8] = f_sat_s8({{24{s8_sum[8]}}, s8_sum});
                end
            end
            `MMX_OP_PADDSW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a   = $signed(i_src1[i*16 +: 16]);
                    s16_b   = $signed(i_src2[i*16 +: 16]);
                    s16_sum = s16_a + s16_b;
                    result[i*16 +: 16] = f_sat_s16({{16{s16_sum[16]}}, s16_sum});
                end
            end
            `MMX_OP_PADDUSB: begin
                for (int i = 0; i < 8; i++) begin
                    u8_sum = {1'b0, i_src1[i*8 +: 8]} + {1'b0, i_src2[i*8 +: 8]};
                    result[i*8 +: 8] = f_sat_us8(u8_sum);
                end
            end
            `MMX_OP_PADDUSW: begin
                for (int i = 0; i < 4; i++) begin
                    u16_sum = {1'b0, i_src1[i*16 +: 16]} + {1'b0, i_src2[i*16 +: 16]};
                    result[i*16 +: 16] = f_sat_us16(u16_sum);
                end
            end
            `MMX_OP_PSUBSB: begin
                for (int i = 0; i < 8; i++) begin
                    s8_a    = $signed(i_src1[i*8 +: 8]);
                    s8_b    = $signed(i_src2[i*8 +: 8]);
                    s8_diff = s8_a - s8_b;
                    result[i*8 +: 8] = f_sat_s8({{24{s8_diff[8]}}, s8_diff});
                end
            end
            `MMX_OP_PSUBSW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a    = $signed(i_src1[i*16 +: 16]);
                    s16_b    = $signed(i_src2[i*16 +: 16]);
                    s16_diff = s16_a - s16_b;
                    result[i*16 +: 16] = f_sat_s16({{16{s16_diff[16]}}, s16_diff});
                end
            end
            `MMX_OP_PSUBUSB: begin
                for (int i = 0; i < 8; i++) begin
                    if (i_src1[i*8 +: 8] > i_src2[i*8 +: 8])
                        result[i*8 +: 8] = i_src1[i*8 +: 8] - i_src2[i*8 +: 8];
                    else
                        result[i*8 +: 8] = 8'h00;
                end
            end
            `MMX_OP_PSUBUSW: begin
                for (int i = 0; i < 4; i++) begin
                    if (i_src1[i*16 +: 16] > i_src2[i*16 +: 16])
                        result[i*16 +: 16] = i_src1[i*16 +: 16] - i_src2[i*16 +: 16];
                    else
                        result[i*16 +: 16] = 16'h0000;
                end
            end
            `MMX_OP_PMULLW: begin
                for (int i = 0; i < 4; i++) begin
                    mul_tmp = i_src1[i*16 +: 16] * i_src2[i*16 +: 16];
                    result[i*16 +: 16] = mul_tmp[15: 0];
                end
            end
            `MMX_OP_PMULHW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a   = $signed(i_src1[i*16 +: 16]);
                    s16_b   = $signed(i_src2[i*16 +: 16]);
                    s32_a   = s16_a * s16_b;
                    result[i*16 +: 16] = s32_a[31: 16];
                end
            end
            `MMX_OP_PMADDWD: begin
                for (int i = 0; i < 2; i++) begin
                    pmadd_acc = 33'sd0;
                    for (int j = 0; j < 2; j++) begin
                        s16_a = $signed(i_src1[(i*2+j)*16 +: 16]);
                        s16_b = $signed(i_src2[(i*2+j)*16 +: 16]);
                        pmadd_tmp = s16_a * s16_b;
                        pmadd_acc = pmadd_acc + {{1{pmadd_tmp[31]}}, pmadd_tmp};
                    end
                    result[i*32 +: 32] = pmadd_acc[31: 0];
                end
            end
            `MMX_OP_PCMPEQB: begin
                for (int i = 0; i < 8; i++)
                    result[i*8 +: 8] = (i_src1[i*8 +: 8] == i_src2[i*8 +: 8]) ? 8'hFF : 8'h00;
            end
            `MMX_OP_PCMPEQW: begin
                for (int i = 0; i < 4; i++)
                    result[i*16 +: 16] = (i_src1[i*16 +: 16] == i_src2[i*16 +: 16]) ? 16'hFFFF : 16'h0000;
            end
            `MMX_OP_PCMPEQD: begin
                for (int i = 0; i < 2; i++)
                    result[i*32 +: 32] = (i_src1[i*32 +: 32] == i_src2[i*32 +: 32]) ? 32'hFFFF_FFFF : 32'h0000_0000;
            end
            `MMX_OP_PCMPGTB: begin
                for (int i = 0; i < 8; i++) begin
                    s8_a = $signed(i_src1[i*8 +: 8]);
                    s8_b = $signed(i_src2[i*8 +: 8]);
                    result[i*8 +: 8] = (s8_a > s8_b) ? 8'hFF : 8'h00;
                end
            end
            `MMX_OP_PCMPGTW: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(i_src1[i*16 +: 16]);
                    s16_b = $signed(i_src2[i*16 +: 16]);
                    result[i*16 +: 16] = (s16_a > s16_b) ? 16'hFFFF : 16'h0000;
                end
            end
            `MMX_OP_PCMPGTD: begin
                for (int i = 0; i < 2; i++) begin
                    s32_a = $signed(i_src1[i*32 +: 32]);
                    s32_b = $signed(i_src2[i*32 +: 32]);
                    result[i*32 +: 32] = (s32_a > s32_b) ? 32'hFFFF_FFFF : 32'h0000_0000;
                end
            end
            `MMX_OP_PAND:  result = i_src1 & i_src2;
            `MMX_OP_PANDN: result = (~i_src1) & i_src2;
            `MMX_OP_POR:   result = i_src1 | i_src2;
            `MMX_OP_PXOR:  result = i_src1 ^ i_src2;
            `MMX_OP_PSLLW, `MMX_OP_PSLLW_IMM: begin
                if (i_subop == `MMX_OP_PSLLW_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 4; i++) begin
                    sh16 = i_src1[i*16 +: 16];
                    if (shamt >= 8'd16)
                        result[i*16 +: 16] = 16'h0000;
                    else
                        result[i*16 +: 16] = sh16 << shamt[3: 0];
                end
            end
            `MMX_OP_PSLLD, `MMX_OP_PSLLD_IMM: begin
                if (i_subop == `MMX_OP_PSLLD_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 2; i++) begin
                    sh32 = i_src1[i*32 +: 32];
                    if (shamt >= 8'd32)
                        result[i*32 +: 32] = 32'h0000_0000;
                    else
                        result[i*32 +: 32] = sh32 << shamt[4: 0];
                end
            end
            `MMX_OP_PSLLQ, `MMX_OP_PSLLQ_IMM: begin
                if (i_subop == `MMX_OP_PSLLQ_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                sh64 = i_src1;
                if (shamt >= 8'd64)
                    result = 64'd0;
                else
                    result = sh64 << shamt[5: 0];
            end
            `MMX_OP_PSRLW, `MMX_OP_PSRLW_IMM: begin
                if (i_subop == `MMX_OP_PSRLW_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 4; i++) begin
                    sh16 = i_src1[i*16 +: 16];
                    if (shamt >= 8'd16)
                        result[i*16 +: 16] = 16'h0000;
                    else
                        result[i*16 +: 16] = sh16 >> shamt[3: 0];
                end
            end
            `MMX_OP_PSRLD, `MMX_OP_PSRLD_IMM: begin
                if (i_subop == `MMX_OP_PSRLD_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 2; i++) begin
                    sh32 = i_src1[i*32 +: 32];
                    if (shamt >= 8'd32)
                        result[i*32 +: 32] = 32'h0000_0000;
                    else
                        result[i*32 +: 32] = sh32 >> shamt[4: 0];
                end
            end
            `MMX_OP_PSRLQ, `MMX_OP_PSRLQ_IMM: begin
                if (i_subop == `MMX_OP_PSRLQ_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                sh64 = i_src1;
                if (shamt >= 8'd64)
                    result = 64'd0;
                else
                    result = sh64 >> shamt[5: 0];
            end
            `MMX_OP_PSRAW, `MMX_OP_PSRAW_IMM: begin
                if (i_subop == `MMX_OP_PSRAW_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(i_src1[i*16 +: 16]);
                    if (shamt >= 8'd16)
                        result[i*16 +: 16] = {16{s16_a[15]}};
                    else
                        result[i*16 +: 16] = s16_a >>> shamt[3: 0];
                end
            end
            `MMX_OP_PSRAD, `MMX_OP_PSRAD_IMM: begin
                if (i_subop == `MMX_OP_PSRAD_IMM)
                    shamt = i_imm8;
                else
                    shamt = i_src2[7: 0];
                for (int i = 0; i < 2; i++) begin
                    s32_a = $signed(i_src1[i*32 +: 32]);
                    if (shamt >= 8'd32)
                        result[i*32 +: 32] = {32{s32_a[31]}};
                    else
                        result[i*32 +: 32] = s32_a >>> shamt[4: 0];
                end
            end
            `MMX_OP_PACKSSWB: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(i_src1[i*16 +: 16]);
                    result[i*8 +: 8] = f_sat_s8({{17{s16_a[15]}}, s16_a});
                    s16_a = $signed(i_src2[i*16 +: 16]);
                    result[(i+4)*8 +: 8] = f_sat_s8({{17{s16_a[15]}}, s16_a});
                end
            end
            `MMX_OP_PACKSSDW: begin
                for (int i = 0; i < 2; i++) begin
                    s32_a = $signed(i_src1[i*32 +: 32]);
                    result[i*16 +: 16] = f_sat_s16({s32_a[31], s32_a});
                    s32_a = $signed(i_src2[i*32 +: 32]);
                    result[(i+2)*16 +: 16] = f_sat_s16({s32_a[31], s32_a});
                end
            end
            `MMX_OP_PACKUSWB: begin
                for (int i = 0; i < 4; i++) begin
                    s16_a = $signed(i_src1[i*16 +: 16]);
                    if (s16_a < 0)
                        result[i*8 +: 8] = 8'h00;
                    else if (s16_a > 16'sd255)
                        result[i*8 +: 8] = 8'hFF;
                    else
                        result[i*8 +: 8] = s16_a[7: 0];
                    s16_a = $signed(i_src2[i*16 +: 16]);
                    if (s16_a < 0)
                        result[(i+4)*8 +: 8] = 8'h00;
                    else if (s16_a > 16'sd255)
                        result[(i+4)*8 +: 8] = 8'hFF;
                    else
                        result[(i+4)*8 +: 8] = s16_a[7: 0];
                end
            end
            `MMX_OP_PUNPCKLBW: begin
                for (int i = 0; i < 4; i++) begin
                    result[(i*2)*8   +: 8] = i_src1[i*8 +: 8];
                    result[(i*2+1)*8 +: 8] = i_src2[i*8 +: 8];
                end
            end
            `MMX_OP_PUNPCKLWD: begin
                for (int i = 0; i < 2; i++) begin
                    result[(i*2)*16   +: 16] = i_src1[i*16 +: 16];
                    result[(i*2+1)*16 +: 16] = i_src2[i*16 +: 16];
                end
            end
            `MMX_OP_PUNPCKLDQ: begin
                result[31:  0] = i_src1[31: 0];
                result[63: 32] = i_src2[31: 0];
            end
            `MMX_OP_PUNPCKHBW: begin
                for (int i = 0; i < 4; i++) begin
                    result[(i*2)*8   +: 8] = i_src1[(i+4)*8 +: 8];
                    result[(i*2+1)*8 +: 8] = i_src2[(i+4)*8 +: 8];
                end
            end
            `MMX_OP_PUNPCKHWD: begin
                for (int i = 0; i < 2; i++) begin
                    result[(i*2)*16   +: 16] = i_src1[(i+2)*16 +: 16];
                    result[(i*2+1)*16 +: 16] = i_src2[(i+2)*16 +: 16];
                end
            end
            `MMX_OP_PUNPCKHDQ: begin
                result[31:  0] = i_src1[63: 32];
                result[63: 32] = i_src2[63: 32];
            end
            default: result = 64'd0;
        endcase
    end

    assign o_result = result;

endmodule
