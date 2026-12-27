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
//  File        : dec_mmx_opcode.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Pentium II MMX opcode decode, grouped by instruction class
// ----------------------------------------------------------------------------
//  Module Overview:
//  Pentium II MMX opcode decoder grouped by instruction class, producing
//  one-hot opcode selects.
// ============================================================================

module dec_mmx_opcode (
    output logic                o_opcode_mmx_MOVQ_move_64_bit,
    output logic                o_opcode_mmx_MOVD_move_32_bit,
    output logic                o_opcode_mmx_PADDB_add_packed_8_bit,
    output logic                o_opcode_mmx_PADDW_add_packed_16_bit,
    output logic                o_opcode_mmx_PADDD_add_packed_32_bit,
    output logic                o_opcode_mmx_PADDQ_add_packed_64_bit,
    output logic                o_opcode_mmx_PSUBB_subtract_packed_8_bit,
    output logic                o_opcode_mmx_PSUBW_subtract_packed_16_bit,
    output logic                o_opcode_mmx_PSUBD_subtract_packed_32_bit,
    output logic                o_opcode_mmx_PSUBQ_subtract_packed_64_bit,
    output logic                o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation,
    output logic                o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation,
    output logic                o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation,
    output logic                o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation,
    output logic                o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation,
    output logic                o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation,
    output logic                o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation,
    output logic                o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation,
    output logic                o_opcode_mmx_PMULLW_multiply_packed_16_bit_low,
    output logic                o_opcode_mmx_PMULHW_multiply_packed_16_bit_high,
    output logic                o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit,
    output logic                o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal,
    output logic                o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal,
    output logic                o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal,
    output logic                o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater,
    output logic                o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater,
    output logic                o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater,
    output logic                o_opcode_mmx_PAND_bitwise_and,
    output logic                o_opcode_mmx_PANDN_bitwise_and_not,
    output logic                o_opcode_mmx_POR_bitwise_or,
    output logic                o_opcode_mmx_PXOR_bitwise_xor,
    output logic                o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit,
    output logic                o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit,
    output logic                o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit,
    output logic                o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit,
    output logic                o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit,
    output logic                o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit,
    output logic                o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit,
    output logic                o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit,
    output logic                o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm,
    output logic                o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm,
    output logic                o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm,
    output logic                o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm,
    output logic                o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm,
    output logic                o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm,
    output logic                o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm,
    output logic                o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm,
    output logic                o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8,
    output logic                o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16,
    output logic                o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8,
    output logic                o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16,
    output logic                o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32,
    output logic                o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64,
    output logic                o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16,
    output logic                o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32,
    output logic                o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64,
    output logic                o_opcode_mmx_EMMS_empty_MMX_state,
    output logic [ 5: 0]        o_mmx_subop,
    output logic                o_opcode_mmx_any,
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    logic         valid_0f;
    logic [ 7: 0] op;
    logic [ 2: 0] modrm_reg;
    logic         modrm_is_register;

    assign valid_0f             = (i_instruction[0][7: 0] == 8'h0F);
    assign op                   = i_instruction[1][7: 0];
    assign modrm_reg            = i_instruction[2][5: 3];
    assign modrm_is_register    = i_instruction[2][7: 6] == 2'b11;
    logic         modrm_reg_is_010;
    logic         modrm_reg_is_100;
    logic         modrm_reg_is_110;
    assign modrm_reg_is_010     = (modrm_reg == 3'b010);
    assign modrm_reg_is_100     = (modrm_reg == 3'b100);
    assign modrm_reg_is_110     = (modrm_reg == 3'b110);

    // ============================================================
    // Data transfer
    // ============================================================
    assign o_opcode_mmx_MOVQ_move_64_bit = valid_0f & ((op == 8'h6F) | (op == 8'h7F));
    assign o_opcode_mmx_MOVD_move_32_bit = valid_0f & ((op == 8'h6E) | (op == 8'h7E));

    // ============================================================
    // Packed integer add / subtract
    // ============================================================
    assign o_opcode_mmx_PADDB_add_packed_8_bit       = valid_0f & (op == 8'hFC);
    assign o_opcode_mmx_PADDW_add_packed_16_bit      = valid_0f & (op == 8'hFD);
    assign o_opcode_mmx_PADDD_add_packed_32_bit      = valid_0f & (op == 8'hFE);
    assign o_opcode_mmx_PADDQ_add_packed_64_bit      = 1'b0;
    assign o_opcode_mmx_PSUBB_subtract_packed_8_bit  = valid_0f & (op == 8'hF8);
    assign o_opcode_mmx_PSUBW_subtract_packed_16_bit = valid_0f & (op == 8'hF9);
    assign o_opcode_mmx_PSUBD_subtract_packed_32_bit = valid_0f & (op == 8'hFA);
    assign o_opcode_mmx_PSUBQ_subtract_packed_64_bit = 1'b0;

    // ============================================================
    // Saturating add / subtract
    // ============================================================
    assign o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation          = valid_0f & (op == 8'hEC);
    assign o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation         = valid_0f & (op == 8'hED);
    assign o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation       = valid_0f & (op == 8'hDC);
    assign o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation      = valid_0f & (op == 8'hDD);
    assign o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation     = valid_0f & (op == 8'hE8);
    assign o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation    = valid_0f & (op == 8'hE9);
    assign o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation  = valid_0f & (op == 8'hD8);
    assign o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation = valid_0f & (op == 8'hD9);

    // ============================================================
    // Multiply
    // ============================================================
    assign o_opcode_mmx_PMULLW_multiply_packed_16_bit_low      = valid_0f & (op == 8'hD5);
    assign o_opcode_mmx_PMULHW_multiply_packed_16_bit_high     = valid_0f & (op == 8'hE5);
    assign o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit = valid_0f & (op == 8'hF5);

    // ============================================================
    // Packed compare
    // ============================================================
    assign o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal    = valid_0f & (op == 8'h74);
    assign o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal   = valid_0f & (op == 8'h75);
    assign o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal   = valid_0f & (op == 8'h76);
    assign o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater  = valid_0f & (op == 8'h64);
    assign o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater = valid_0f & (op == 8'h65);
    assign o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater = valid_0f & (op == 8'h66);

    // ============================================================
    // Packed logical
    // ============================================================
    assign o_opcode_mmx_PAND_bitwise_and      = valid_0f & (op == 8'hDB);
    assign o_opcode_mmx_PANDN_bitwise_and_not = valid_0f & (op == 8'hDF);
    assign o_opcode_mmx_POR_bitwise_or        = valid_0f & (op == 8'hEB);
    assign o_opcode_mmx_PXOR_bitwise_xor      = valid_0f & (op == 8'hEF);

    // ============================================================
    // Packed shift by register
    // ============================================================
    assign o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit     = valid_0f & (op == 8'hF1);
    assign o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit     = valid_0f & (op == 8'hF2);
    assign o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit     = valid_0f & (op == 8'hF3);
    assign o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit    = valid_0f & (op == 8'hD1);
    assign o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit    = valid_0f & (op == 8'hD2);
    assign o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit    = valid_0f & (op == 8'hD3);
    assign o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit = valid_0f & (op == 8'hE1);
    assign o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit = valid_0f & (op == 8'hE2);

    // ============================================================
    // Packed shift by immediate
    // ============================================================
    assign o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm     = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_110;
    assign o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm     = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_110;
    assign o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm     = valid_0f & (op == 8'h73) & modrm_is_register & modrm_reg_is_110;
    assign o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm    = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_010;
    assign o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm    = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_010;
    assign o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm    = valid_0f & (op == 8'h73) & modrm_is_register & modrm_reg_is_010;
    assign o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_100;
    assign o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_100;

    // ============================================================
    // Pack / unpack
    // ============================================================
    assign o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8   = valid_0f & (op == 8'h63);
    assign o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16  = valid_0f & (op == 8'h6B);
    assign o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8 = valid_0f & (op == 8'h67);
    assign o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16    = valid_0f & (op == 8'h68);
    assign o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32   = valid_0f & (op == 8'h69);
    assign o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64   = valid_0f & (op == 8'h6A);
    assign o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16     = valid_0f & (op == 8'h60);
    assign o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32    = valid_0f & (op == 8'h61);
    assign o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64    = valid_0f & (op == 8'h62);

    // ============================================================
    // MMX state
    // ============================================================
    assign o_opcode_mmx_EMMS_empty_MMX_state = valid_0f & (op == 8'h77);

    // ============================================================
    // Aggregate hit
    // ============================================================
    assign o_opcode_mmx_any = o_opcode_mmx_MOVQ_move_64_bit
        | o_opcode_mmx_MOVD_move_32_bit
        | o_opcode_mmx_PADDB_add_packed_8_bit
        | o_opcode_mmx_PADDW_add_packed_16_bit
        | o_opcode_mmx_PADDD_add_packed_32_bit
        | o_opcode_mmx_PADDQ_add_packed_64_bit
        | o_opcode_mmx_PSUBB_subtract_packed_8_bit
        | o_opcode_mmx_PSUBW_subtract_packed_16_bit
        | o_opcode_mmx_PSUBD_subtract_packed_32_bit
        | o_opcode_mmx_PSUBQ_subtract_packed_64_bit
        | o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation
        | o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation
        | o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation
        | o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation
        | o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation
        | o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation
        | o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation
        | o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation
        | o_opcode_mmx_PMULLW_multiply_packed_16_bit_low
        | o_opcode_mmx_PMULHW_multiply_packed_16_bit_high
        | o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit
        | o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal
        | o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal
        | o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal
        | o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater
        | o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater
        | o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater
        | o_opcode_mmx_PAND_bitwise_and
        | o_opcode_mmx_PANDN_bitwise_and_not
        | o_opcode_mmx_POR_bitwise_or
        | o_opcode_mmx_PXOR_bitwise_xor
        | o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit
        | o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit
        | o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit
        | o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit
        | o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit
        | o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit
        | o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit
        | o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit
        | o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm
        | o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm
        | o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm
        | o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm
        | o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm
        | o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm
        | o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm
        | o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm
        | o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8
        | o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16
        | o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8
        | o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16
        | o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32
        | o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64
        | o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16
        | o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32
        | o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64
        | o_opcode_mmx_EMMS_empty_MMX_state;

    // Opcode and ModR/M matches are mutually exclusive. Encode their suboperations in parallel.
    assign o_mmx_subop =
        ({6{o_opcode_mmx_MOVD_move_32_bit}} & 6'd1) |
        ({6{o_opcode_mmx_PADDB_add_packed_8_bit}} & 6'd2) |
        ({6{o_opcode_mmx_PADDW_add_packed_16_bit}} & 6'd3) |
        ({6{o_opcode_mmx_PADDD_add_packed_32_bit}} & 6'd4) |
        ({6{o_opcode_mmx_PSUBB_subtract_packed_8_bit}} & 6'd6) |
        ({6{o_opcode_mmx_PSUBW_subtract_packed_16_bit}} & 6'd7) |
        ({6{o_opcode_mmx_PSUBD_subtract_packed_32_bit}} & 6'd8) |
        ({6{o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation}} & 6'd10) |
        ({6{o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation}} & 6'd11) |
        ({6{o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation}} & 6'd12) |
        ({6{o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation}} & 6'd13) |
        ({6{o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation}} & 6'd14) |
        ({6{o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation}} & 6'd15) |
        ({6{o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation}} & 6'd16) |
        ({6{o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation}} & 6'd17) |
        ({6{o_opcode_mmx_PMULLW_multiply_packed_16_bit_low}} & 6'd18) |
        ({6{o_opcode_mmx_PMULHW_multiply_packed_16_bit_high}} & 6'd19) |
        ({6{o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit}} & 6'd20) |
        ({6{o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal}} & 6'd21) |
        ({6{o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal}} & 6'd22) |
        ({6{o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal}} & 6'd23) |
        ({6{o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater}} & 6'd24) |
        ({6{o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater}} & 6'd25) |
        ({6{o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater}} & 6'd26) |
        ({6{o_opcode_mmx_PAND_bitwise_and}} & 6'd27) |
        ({6{o_opcode_mmx_PANDN_bitwise_and_not}} & 6'd28) |
        ({6{o_opcode_mmx_POR_bitwise_or}} & 6'd29) |
        ({6{o_opcode_mmx_PXOR_bitwise_xor}} & 6'd30) |
        ({6{o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit}} & 6'd31) |
        ({6{o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit}} & 6'd32) |
        ({6{o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit}} & 6'd33) |
        ({6{o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit}} & 6'd34) |
        ({6{o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit}} & 6'd35) |
        ({6{o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit}} & 6'd36) |
        ({6{o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit}} & 6'd37) |
        ({6{o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit}} & 6'd38) |
        ({6{o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm}} & 6'd39) |
        ({6{o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm}} & 6'd40) |
        ({6{o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm}} & 6'd41) |
        ({6{o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm}} & 6'd42) |
        ({6{o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm}} & 6'd43) |
        ({6{o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm}} & 6'd44) |
        ({6{o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm}} & 6'd45) |
        ({6{o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm}} & 6'd46) |
        ({6{o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8}} & 6'd47) |
        ({6{o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16}} & 6'd48) |
        ({6{o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8}} & 6'd49) |
        ({6{o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16}} & 6'd50) |
        ({6{o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32}} & 6'd51) |
        ({6{o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64}} & 6'd52) |
        ({6{o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16}} & 6'd53) |
        ({6{o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32}} & 6'd54) |
        ({6{o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64}} & 6'd55) |
        ({6{o_opcode_mmx_EMMS_empty_MMX_state}} & 6'd56);

endmodule
