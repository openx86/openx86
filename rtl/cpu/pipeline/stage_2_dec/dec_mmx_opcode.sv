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
//  File       : dec_mmx_opcode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Pentium II MMX opcode decoder grouped by instruction class, producing
//  one-hot opcode selects.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_mmx_MOVQ, o_opcode_mmx_MOVD,
//  o_opcode_mmx_PADDB, o_opcode_mmx_PADDW, o_opcode_mmx_PADDD,
//  o_opcode_mmx_PADDQ, o_opcode_mmx_PSUBB, among others.
//
//  Continuous assignments include o_opcode_mmx_MOVQ = valid_0f & ((op ==
//  8'h6F) | (op == 8'h7F)); o_opcode_mmx_MOVD = valid_0f & ((op == 8'h6E) |
//  (op == 8'h7E)); o_opcode_mmx_PADDB = valid_0f & (op == 8'hFC);
//  o_opcode_mmx_PADDW = valid_0f & (op == 8'hFD); o_opcode_mmx_PADDD =
//  valid_0f & (op == 8'hFE).
// ============================================================================

module dec_mmx_opcode (
    output logic              o_opcode_mmx_MOVQ,       // move_64_bit
    output logic              o_opcode_mmx_MOVD,       // move_32_bit
    output logic              o_opcode_mmx_PADDB,      // add_packed_8_bit
    output logic              o_opcode_mmx_PADDW,      // add_packed_16_bit
    output logic              o_opcode_mmx_PADDD,      // add_packed_32_bit
    output logic              o_opcode_mmx_PADDQ,      // add_packed_64_bit
    output logic              o_opcode_mmx_PSUBB,      // subtract_packed_8_bit
    output logic              o_opcode_mmx_PSUBW,      // subtract_packed_16_bit
    output logic              o_opcode_mmx_PSUBD,      // subtract_packed_32_bit
    output logic              o_opcode_mmx_PSUBQ,      // subtract_packed_64_bit
    output logic              o_opcode_mmx_PADDSB,     // add_packed_8_bit_signed_saturation
    output logic              o_opcode_mmx_PADDSW,     // add_packed_16_bit_signed_saturation
    output logic              o_opcode_mmx_PADDUSB,    // add_packed_8_bit_unsigned_saturation
    output logic              o_opcode_mmx_PADDUSW,    // add_packed_16_bit_unsigned_saturation
    output logic              o_opcode_mmx_PSUBSB,     // subtract_packed_8_bit_signed_saturation
    output logic              o_opcode_mmx_PSUBSW,     // subtract_packed_16_bit_signed_saturation
    output logic              o_opcode_mmx_PSUBUSB,    // subtract_packed_8_bit_unsigned_saturation
    output logic              o_opcode_mmx_PSUBUSW,    // subtract_packed_16_bit_unsigned_saturation
    output logic              o_opcode_mmx_PMULLW,     // multiply_packed_16_bit_low
    output logic              o_opcode_mmx_PMULHW,     // multiply_packed_16_bit_high
    output logic              o_opcode_mmx_PMADDWD,    // multiply_and_add_packed_16_bit
    output logic              o_opcode_mmx_PCMPEQB,    // compare_packed_8_bit_equal
    output logic              o_opcode_mmx_PCMPEQW,    // compare_packed_16_bit_equal
    output logic              o_opcode_mmx_PCMPEQD,    // compare_packed_32_bit_equal
    output logic              o_opcode_mmx_PCMPGTB,    // compare_packed_8_bit_greater
    output logic              o_opcode_mmx_PCMPGTW,    // compare_packed_16_bit_greater
    output logic              o_opcode_mmx_PCMPGTD,    // compare_packed_32_bit_greater
    output logic              o_opcode_mmx_PAND,       // bitwise_and
    output logic              o_opcode_mmx_PANDN,      // bitwise_and_not
    output logic              o_opcode_mmx_POR,        // bitwise_or
    output logic              o_opcode_mmx_PXOR,       // bitwise_xor
    output logic              o_opcode_mmx_PSLLW,      // shift_left_logical_packed_16_bit
    output logic              o_opcode_mmx_PSLLD,      // shift_left_logical_packed_32_bit
    output logic              o_opcode_mmx_PSLLQ,      // shift_left_logical_packed_64_bit
    output logic              o_opcode_mmx_PSRLW,      // shift_right_logical_packed_16_bit
    output logic              o_opcode_mmx_PSRLD,      // shift_right_logical_packed_32_bit
    output logic              o_opcode_mmx_PSRLQ,      // shift_right_logical_packed_64_bit
    output logic              o_opcode_mmx_PSRAW,      // shift_right_arithmetic_packed_16_bit
    output logic              o_opcode_mmx_PSRAD,      // shift_right_arithmetic_packed_32_bit
    output logic              o_opcode_mmx_PSLLW_imm,  // shift_left_logical_packed_16_bit
    output logic              o_opcode_mmx_PSLLD_imm,  // shift_left_logical_packed_32_bit
    output logic              o_opcode_mmx_PSLLQ_imm,  // shift_left_logical_packed_64_bit
    output logic              o_opcode_mmx_PSRLW_imm,  // shift_right_logical_packed_16_bit
    output logic              o_opcode_mmx_PSRLD_imm,  // shift_right_logical_packed_32_bit
    output logic              o_opcode_mmx_PSRLQ_imm,  // shift_right_logical_packed_64_bit
    output logic              o_opcode_mmx_PSRAW_imm,  // shift_right_arithmetic_packed_16_bit
    output logic              o_opcode_mmx_PSRAD_imm,  // shift_right_arithmetic_packed_32_bit
    output logic              o_opcode_mmx_PACKSSWB,   // pack_signed_saturate_16_to_8
    output logic              o_opcode_mmx_PACKSSDW,   // pack_signed_saturate_32_to_16
    output logic              o_opcode_mmx_PACKUSWB,   // pack_unsigned_saturate_16_to_8
    output logic              o_opcode_mmx_PUNPCKHBW,  // unpack_high_packed_8_to_16
    output logic              o_opcode_mmx_PUNPCKHWD,  // unpack_high_packed_16_to_32
    output logic              o_opcode_mmx_PUNPCKHDQ,  // unpack_high_packed_32_to_64
    output logic              o_opcode_mmx_PUNPCKLBW,  // unpack_low_packed_8_to_16
    output logic              o_opcode_mmx_PUNPCKLWD,  // unpack_low_packed_16_to_32
    output logic              o_opcode_mmx_PUNPCKLDQ,  // unpack_low_packed_32_to_64
    output logic              o_opcode_mmx_EMMS,       // empty_MMX_state
    output logic [5: 0]       o_mmx_subop, // MMX subop
    output logic              o_opcode_mmx_any, // Opcode MMX any
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    wire logic         valid_0f          = (i_instruction[0][7: 0] == 8'h0F);
    wire logic [ 7: 0] op                = i_instruction[1][7: 0];
    wire logic [ 2: 0] modrm_reg         = i_instruction[2][5: 3];
    wire logic         modrm_is_register = i_instruction[2][7: 6] == 2'b11;
    wire logic         modrm_reg_is_010  = (modrm_reg == 3'b010);
    wire logic         modrm_reg_is_100  = (modrm_reg == 3'b100);
    wire logic         modrm_reg_is_110  = (modrm_reg == 3'b110);

    // ============================================================
    // Data transfer
    // ============================================================
    assign o_opcode_mmx_MOVQ = valid_0f & ((op == 8'h6F) | (op == 8'h7F)); // move_64_bit
    assign o_opcode_mmx_MOVD = valid_0f & ((op == 8'h6E) | (op == 8'h7E)); // move_32_bit

    // ============================================================
    // Packed integer add / subtract
    // ============================================================
    assign o_opcode_mmx_PADDB = valid_0f & (op == 8'hFC); // add_packed_8_bit
    assign o_opcode_mmx_PADDW = valid_0f & (op == 8'hFD); // add_packed_16_bit
    assign o_opcode_mmx_PADDD = valid_0f & (op == 8'hFE); // add_packed_32_bit
    assign o_opcode_mmx_PADDQ = 1'b0; // add_packed_64_bit
    assign o_opcode_mmx_PSUBB = valid_0f & (op == 8'hF8); // subtract_packed_8_bit
    assign o_opcode_mmx_PSUBW = valid_0f & (op == 8'hF9); // subtract_packed_16_bit
    assign o_opcode_mmx_PSUBD = valid_0f & (op == 8'hFA); // subtract_packed_32_bit
    assign o_opcode_mmx_PSUBQ = 1'b0; // subtract_packed_64_bit

    // ============================================================
    // Saturating add / subtract
    // ============================================================
    assign o_opcode_mmx_PADDSB  = valid_0f & (op == 8'hEC); // add_packed_8_bit_signed_saturation
    assign o_opcode_mmx_PADDSW  = valid_0f & (op == 8'hED); // add_packed_16_bit_signed_saturation
    assign o_opcode_mmx_PADDUSB = valid_0f & (op == 8'hDC); // add_packed_8_bit_unsigned_saturation
    assign o_opcode_mmx_PADDUSW = valid_0f & (op == 8'hDD); // add_packed_16_bit_unsigned_saturation
    assign o_opcode_mmx_PSUBSB  = valid_0f & (op == 8'hE8); // subtract_packed_8_bit_signed_saturation
    assign o_opcode_mmx_PSUBSW  = valid_0f & (op == 8'hE9); // subtract_packed_16_bit_signed_saturation
    assign o_opcode_mmx_PSUBUSB = valid_0f & (op == 8'hD8); // subtract_packed_8_bit_unsigned_saturation
    assign o_opcode_mmx_PSUBUSW = valid_0f & (op == 8'hD9); // subtract_packed_16_bit_unsigned_saturation

    // ============================================================
    // Multiply
    // ============================================================
    assign o_opcode_mmx_PMULLW  = valid_0f & (op == 8'hD5); // multiply_packed_16_bit_low
    assign o_opcode_mmx_PMULHW  = valid_0f & (op == 8'hE5); // multiply_packed_16_bit_high
    assign o_opcode_mmx_PMADDWD = valid_0f & (op == 8'hF5); // multiply_and_add_packed_16_bit

    // ============================================================
    // Packed compare
    // ============================================================
    assign o_opcode_mmx_PCMPEQB = valid_0f & (op == 8'h74); // compare_packed_8_bit_equal
    assign o_opcode_mmx_PCMPEQW = valid_0f & (op == 8'h75); // compare_packed_16_bit_equal
    assign o_opcode_mmx_PCMPEQD = valid_0f & (op == 8'h76); // compare_packed_32_bit_equal
    assign o_opcode_mmx_PCMPGTB = valid_0f & (op == 8'h64); // compare_packed_8_bit_greater
    assign o_opcode_mmx_PCMPGTW = valid_0f & (op == 8'h65); // compare_packed_16_bit_greater
    assign o_opcode_mmx_PCMPGTD = valid_0f & (op == 8'h66); // compare_packed_32_bit_greater

    // ============================================================
    // Packed logical
    // ============================================================
    assign o_opcode_mmx_PAND  = valid_0f & (op == 8'hDB); // bitwise_and
    assign o_opcode_mmx_PANDN = valid_0f & (op == 8'hDF); // bitwise_and_not
    assign o_opcode_mmx_POR   = valid_0f & (op == 8'hEB); // bitwise_or
    assign o_opcode_mmx_PXOR  = valid_0f & (op == 8'hEF); // bitwise_xor

    // ============================================================
    // Packed shift by register
    // ============================================================
    assign o_opcode_mmx_PSLLW = valid_0f & (op == 8'hF1); // shift_left_logical_packed_16_bit
    assign o_opcode_mmx_PSLLD = valid_0f & (op == 8'hF2); // shift_left_logical_packed_32_bit
    assign o_opcode_mmx_PSLLQ = valid_0f & (op == 8'hF3); // shift_left_logical_packed_64_bit
    assign o_opcode_mmx_PSRLW = valid_0f & (op == 8'hD1); // shift_right_logical_packed_16_bit
    assign o_opcode_mmx_PSRLD = valid_0f & (op == 8'hD2); // shift_right_logical_packed_32_bit
    assign o_opcode_mmx_PSRLQ = valid_0f & (op == 8'hD3); // shift_right_logical_packed_64_bit
    assign o_opcode_mmx_PSRAW = valid_0f & (op == 8'hE1); // shift_right_arithmetic_packed_16_bit
    assign o_opcode_mmx_PSRAD = valid_0f & (op == 8'hE2); // shift_right_arithmetic_packed_32_bit

    // ============================================================
    // Packed shift by immediate
    // ============================================================
    assign o_opcode_mmx_PSLLW_imm = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_110; // shift_left_logical_packed_16_bit
    assign o_opcode_mmx_PSLLD_imm = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_110; // shift_left_logical_packed_32_bit
    assign o_opcode_mmx_PSLLQ_imm = valid_0f & (op == 8'h73) & modrm_is_register & modrm_reg_is_110; // shift_left_logical_packed_64_bit
    assign o_opcode_mmx_PSRLW_imm = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_010; // shift_right_logical_packed_16_bit
    assign o_opcode_mmx_PSRLD_imm = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_010; // shift_right_logical_packed_32_bit
    assign o_opcode_mmx_PSRLQ_imm = valid_0f & (op == 8'h73) & modrm_is_register & modrm_reg_is_010; // shift_right_logical_packed_64_bit
    assign o_opcode_mmx_PSRAW_imm = valid_0f & (op == 8'h71) & modrm_is_register & modrm_reg_is_100; // shift_right_arithmetic_packed_16_bit
    assign o_opcode_mmx_PSRAD_imm = valid_0f & (op == 8'h72) & modrm_is_register & modrm_reg_is_100; // shift_right_arithmetic_packed_32_bit

    // ============================================================
    // Pack / unpack
    // ============================================================
    assign o_opcode_mmx_PACKSSWB  = valid_0f & (op == 8'h63); // pack_signed_saturate_16_to_8
    assign o_opcode_mmx_PACKSSDW  = valid_0f & (op == 8'h6B); // pack_signed_saturate_32_to_16
    assign o_opcode_mmx_PACKUSWB  = valid_0f & (op == 8'h67); // pack_unsigned_saturate_16_to_8
    assign o_opcode_mmx_PUNPCKHBW = valid_0f & (op == 8'h68); // unpack_high_packed_8_to_16
    assign o_opcode_mmx_PUNPCKHWD = valid_0f & (op == 8'h69); // unpack_high_packed_16_to_32
    assign o_opcode_mmx_PUNPCKHDQ = valid_0f & (op == 8'h6A); // unpack_high_packed_32_to_64
    assign o_opcode_mmx_PUNPCKLBW = valid_0f & (op == 8'h60); // unpack_low_packed_8_to_16
    assign o_opcode_mmx_PUNPCKLWD = valid_0f & (op == 8'h61); // unpack_low_packed_16_to_32
    assign o_opcode_mmx_PUNPCKLDQ = valid_0f & (op == 8'h62); // unpack_low_packed_32_to_64

    // ============================================================
    // MMX state
    // ============================================================
    assign o_opcode_mmx_EMMS = valid_0f & (op == 8'h77); // empty_MMX_state

    // ============================================================
    // Aggregate hit
    // ============================================================
    assign o_opcode_mmx_any = o_opcode_mmx_MOVQ
        | o_opcode_mmx_MOVD
        | o_opcode_mmx_PADDB
        | o_opcode_mmx_PADDW
        | o_opcode_mmx_PADDD
        | o_opcode_mmx_PADDQ
        | o_opcode_mmx_PSUBB
        | o_opcode_mmx_PSUBW
        | o_opcode_mmx_PSUBD
        | o_opcode_mmx_PSUBQ
        | o_opcode_mmx_PADDSB
        | o_opcode_mmx_PADDSW
        | o_opcode_mmx_PADDUSB
        | o_opcode_mmx_PADDUSW
        | o_opcode_mmx_PSUBSB
        | o_opcode_mmx_PSUBSW
        | o_opcode_mmx_PSUBUSB
        | o_opcode_mmx_PSUBUSW
        | o_opcode_mmx_PMULLW
        | o_opcode_mmx_PMULHW
        | o_opcode_mmx_PMADDWD
        | o_opcode_mmx_PCMPEQB
        | o_opcode_mmx_PCMPEQW
        | o_opcode_mmx_PCMPEQD
        | o_opcode_mmx_PCMPGTB
        | o_opcode_mmx_PCMPGTW
        | o_opcode_mmx_PCMPGTD
        | o_opcode_mmx_PAND
        | o_opcode_mmx_PANDN
        | o_opcode_mmx_POR
        | o_opcode_mmx_PXOR
        | o_opcode_mmx_PSLLW
        | o_opcode_mmx_PSLLD
        | o_opcode_mmx_PSLLQ
        | o_opcode_mmx_PSRLW
        | o_opcode_mmx_PSRLD
        | o_opcode_mmx_PSRLQ
        | o_opcode_mmx_PSRAW
        | o_opcode_mmx_PSRAD
        | o_opcode_mmx_PSLLW_imm
        | o_opcode_mmx_PSLLD_imm
        | o_opcode_mmx_PSLLQ_imm
        | o_opcode_mmx_PSRLW_imm
        | o_opcode_mmx_PSRLD_imm
        | o_opcode_mmx_PSRLQ_imm
        | o_opcode_mmx_PSRAW_imm
        | o_opcode_mmx_PSRAD_imm
        | o_opcode_mmx_PACKSSWB
        | o_opcode_mmx_PACKSSDW
        | o_opcode_mmx_PACKUSWB
        | o_opcode_mmx_PUNPCKHBW
        | o_opcode_mmx_PUNPCKHWD
        | o_opcode_mmx_PUNPCKHDQ
        | o_opcode_mmx_PUNPCKLBW
        | o_opcode_mmx_PUNPCKLWD
        | o_opcode_mmx_PUNPCKLDQ
        | o_opcode_mmx_EMMS;

    // Opcode and ModR/M matches are mutually exclusive. Encode their suboperations in parallel.
    assign o_mmx_subop =
        ({6{o_opcode_mmx_MOVD}} & 6'd1) |
        ({6{o_opcode_mmx_PADDB}} & 6'd2) |
        ({6{o_opcode_mmx_PADDW}} & 6'd3) |
        ({6{o_opcode_mmx_PADDD}} & 6'd4) |
        ({6{o_opcode_mmx_PSUBB}} & 6'd6) |
        ({6{o_opcode_mmx_PSUBW}} & 6'd7) |
        ({6{o_opcode_mmx_PSUBD}} & 6'd8) |
        ({6{o_opcode_mmx_PADDSB}} & 6'd10) |
        ({6{o_opcode_mmx_PADDSW}} & 6'd11) |
        ({6{o_opcode_mmx_PADDUSB}} & 6'd12) |
        ({6{o_opcode_mmx_PADDUSW}} & 6'd13) |
        ({6{o_opcode_mmx_PSUBSB}} & 6'd14) |
        ({6{o_opcode_mmx_PSUBSW}} & 6'd15) |
        ({6{o_opcode_mmx_PSUBUSB}} & 6'd16) |
        ({6{o_opcode_mmx_PSUBUSW}} & 6'd17) |
        ({6{o_opcode_mmx_PMULLW}} & 6'd18) |
        ({6{o_opcode_mmx_PMULHW}} & 6'd19) |
        ({6{o_opcode_mmx_PMADDWD}} & 6'd20) |
        ({6{o_opcode_mmx_PCMPEQB}} & 6'd21) |
        ({6{o_opcode_mmx_PCMPEQW}} & 6'd22) |
        ({6{o_opcode_mmx_PCMPEQD}} & 6'd23) |
        ({6{o_opcode_mmx_PCMPGTB}} & 6'd24) |
        ({6{o_opcode_mmx_PCMPGTW}} & 6'd25) |
        ({6{o_opcode_mmx_PCMPGTD}} & 6'd26) |
        ({6{o_opcode_mmx_PAND}} & 6'd27) |
        ({6{o_opcode_mmx_PANDN}} & 6'd28) |
        ({6{o_opcode_mmx_POR}} & 6'd29) |
        ({6{o_opcode_mmx_PXOR}} & 6'd30) |
        ({6{o_opcode_mmx_PSLLW}} & 6'd31) |
        ({6{o_opcode_mmx_PSLLD}} & 6'd32) |
        ({6{o_opcode_mmx_PSLLQ}} & 6'd33) |
        ({6{o_opcode_mmx_PSRLW}} & 6'd34) |
        ({6{o_opcode_mmx_PSRLD}} & 6'd35) |
        ({6{o_opcode_mmx_PSRLQ}} & 6'd36) |
        ({6{o_opcode_mmx_PSRAW}} & 6'd37) |
        ({6{o_opcode_mmx_PSRAD}} & 6'd38) |
        ({6{o_opcode_mmx_PSLLW_imm}} & 6'd39) |
        ({6{o_opcode_mmx_PSLLD_imm}} & 6'd40) |
        ({6{o_opcode_mmx_PSLLQ_imm}} & 6'd41) |
        ({6{o_opcode_mmx_PSRLW_imm}} & 6'd42) |
        ({6{o_opcode_mmx_PSRLD_imm}} & 6'd43) |
        ({6{o_opcode_mmx_PSRLQ_imm}} & 6'd44) |
        ({6{o_opcode_mmx_PSRAW_imm}} & 6'd45) |
        ({6{o_opcode_mmx_PSRAD_imm}} & 6'd46) |
        ({6{o_opcode_mmx_PACKSSWB}} & 6'd47) |
        ({6{o_opcode_mmx_PACKSSDW}} & 6'd48) |
        ({6{o_opcode_mmx_PACKUSWB}} & 6'd49) |
        ({6{o_opcode_mmx_PUNPCKHBW}} & 6'd50) |
        ({6{o_opcode_mmx_PUNPCKHWD}} & 6'd51) |
        ({6{o_opcode_mmx_PUNPCKHDQ}} & 6'd52) |
        ({6{o_opcode_mmx_PUNPCKLBW}} & 6'd53) |
        ({6{o_opcode_mmx_PUNPCKLWD}} & 6'd54) |
        ({6{o_opcode_mmx_PUNPCKLDQ}} & 6'd55) |
        ({6{o_opcode_mmx_EMMS}} & 6'd56);

endmodule
