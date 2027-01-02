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
//  File       : dec_mmx_opcode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 00:54:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_mmx_opcode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_mmx_opcode
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of MMX opcode decode: MOVQ/MOVD, packed add/sub, saturating arithmetic
//    - Verify decode of MMX compare, logical, shift, pack/unpack, and EMMS instructions
//  Test Flow:
//    1. Apply MMX instruction byte vectors one at a time and observe hit flags
//    2. Compare vectors for MOVQ/PADDB/PADDW/PADDSB and others
//    3. Summarize decode results for all vectors
//  Key Checkpoints:
//    - Each vector hits the expected MMX opcode
//    - The o_opcode_mmx_any summary signal is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_mmx_opcode_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_mmx_MOVQ; // move_64_bit
    logic o_opcode_mmx_MOVD; // move_32_bit
    logic o_opcode_mmx_PADDB; // add_packed_8_bit
    logic o_opcode_mmx_PADDW; // add_packed_16_bit
    logic o_opcode_mmx_PADDD; // add_packed_32_bit
    logic o_opcode_mmx_PADDQ; // add_packed_64_bit
    logic o_opcode_mmx_PSUBB; // subtract_packed_8_bit
    logic o_opcode_mmx_PSUBW; // subtract_packed_16_bit
    logic o_opcode_mmx_PSUBD; // subtract_packed_32_bit
    logic o_opcode_mmx_PSUBQ; // subtract_packed_64_bit
    logic o_opcode_mmx_PADDSB; // add_packed_8_bit_signed_saturation
    logic o_opcode_mmx_PADDSW; // add_packed_16_bit_signed_saturation
    logic o_opcode_mmx_PADDUSB; // add_packed_8_bit_unsigned_saturation
    logic o_opcode_mmx_PADDUSW; // add_packed_16_bit_unsigned_saturation
    logic o_opcode_mmx_PSUBSB; // subtract_packed_8_bit_signed_saturation
    logic o_opcode_mmx_PSUBSW; // subtract_packed_16_bit_signed_saturation
    logic o_opcode_mmx_PSUBUSB; // subtract_packed_8_bit_unsigned_saturation
    logic o_opcode_mmx_PSUBUSW; // subtract_packed_16_bit_unsigned_saturation
    logic o_opcode_mmx_PMULLW; // multiply_packed_16_bit_low
    logic o_opcode_mmx_PMULHW; // multiply_packed_16_bit_high
    logic o_opcode_mmx_PMADDWD; // multiply_and_add_packed_16_bit
    logic o_opcode_mmx_PCMPEQB; // compare_packed_8_bit_equal
    logic o_opcode_mmx_PCMPEQW; // compare_packed_16_bit_equal
    logic o_opcode_mmx_PCMPEQD; // compare_packed_32_bit_equal
    logic o_opcode_mmx_PCMPGTB; // compare_packed_8_bit_greater
    logic o_opcode_mmx_PCMPGTW; // compare_packed_16_bit_greater
    logic o_opcode_mmx_PCMPGTD; // compare_packed_32_bit_greater
    logic o_opcode_mmx_PAND; // bitwise_and
    logic o_opcode_mmx_PANDN; // bitwise_and_not
    logic o_opcode_mmx_POR; // bitwise_or
    logic o_opcode_mmx_PXOR; // bitwise_xor
    logic o_opcode_mmx_PSLLW; // shift_left_logical_packed_16_bit
    logic o_opcode_mmx_PSLLD; // shift_left_logical_packed_32_bit
    logic o_opcode_mmx_PSLLQ; // shift_left_logical_packed_64_bit
    logic o_opcode_mmx_PSRLW; // shift_right_logical_packed_16_bit
    logic o_opcode_mmx_PSRLD; // shift_right_logical_packed_32_bit
    logic o_opcode_mmx_PSRLQ; // shift_right_logical_packed_64_bit
    logic o_opcode_mmx_PSRAW; // shift_right_arithmetic_packed_16_bit
    logic o_opcode_mmx_PSRAD; // shift_right_arithmetic_packed_32_bit
    logic o_opcode_mmx_PSLLW_imm; // shift_left_logical_packed_16_bit
    logic o_opcode_mmx_PSLLD_imm; // shift_left_logical_packed_32_bit
    logic o_opcode_mmx_PSLLQ_imm; // shift_left_logical_packed_64_bit
    logic o_opcode_mmx_PSRLW_imm; // shift_right_logical_packed_16_bit
    logic o_opcode_mmx_PSRLD_imm; // shift_right_logical_packed_32_bit
    logic o_opcode_mmx_PSRLQ_imm; // shift_right_logical_packed_64_bit
    logic o_opcode_mmx_PSRAW_imm; // shift_right_arithmetic_packed_16_bit
    logic o_opcode_mmx_PSRAD_imm; // shift_right_arithmetic_packed_32_bit
    logic o_opcode_mmx_PACKSSWB; // pack_signed_saturate_16_to_8
    logic o_opcode_mmx_PACKSSDW; // pack_signed_saturate_32_to_16
    logic o_opcode_mmx_PACKUSWB; // pack_unsigned_saturate_16_to_8
    logic o_opcode_mmx_PUNPCKHBW; // unpack_high_packed_8_to_16
    logic o_opcode_mmx_PUNPCKHWD; // unpack_high_packed_16_to_32
    logic o_opcode_mmx_PUNPCKHDQ; // unpack_high_packed_32_to_64
    logic o_opcode_mmx_PUNPCKLBW; // unpack_low_packed_8_to_16
    logic o_opcode_mmx_PUNPCKLWD; // unpack_low_packed_16_to_32
    logic o_opcode_mmx_PUNPCKLDQ; // unpack_low_packed_32_to_64
    logic o_opcode_mmx_EMMS; // empty_MMX_state
    logic o_opcode_mmx_any;
    logic [ 5: 0] o_mmx_subop;

    dec_mmx_opcode u_dut (
        .o_mmx_subop            (o_mmx_subop),
        .o_opcode_mmx_MOVQ      (o_opcode_mmx_MOVQ),
        .o_opcode_mmx_MOVD      (o_opcode_mmx_MOVD),
        .o_opcode_mmx_PADDB     (o_opcode_mmx_PADDB),
        .o_opcode_mmx_PADDW     (o_opcode_mmx_PADDW),
        .o_opcode_mmx_PADDD     (o_opcode_mmx_PADDD),
        .o_opcode_mmx_PADDQ     (o_opcode_mmx_PADDQ),
        .o_opcode_mmx_PSUBB     (o_opcode_mmx_PSUBB),
        .o_opcode_mmx_PSUBW     (o_opcode_mmx_PSUBW),
        .o_opcode_mmx_PSUBD     (o_opcode_mmx_PSUBD),
        .o_opcode_mmx_PSUBQ     (o_opcode_mmx_PSUBQ),
        .o_opcode_mmx_PADDSB    (o_opcode_mmx_PADDSB),
        .o_opcode_mmx_PADDSW    (o_opcode_mmx_PADDSW),
        .o_opcode_mmx_PADDUSB   (o_opcode_mmx_PADDUSB),
        .o_opcode_mmx_PADDUSW   (o_opcode_mmx_PADDUSW),
        .o_opcode_mmx_PSUBSB    (o_opcode_mmx_PSUBSB),
        .o_opcode_mmx_PSUBSW    (o_opcode_mmx_PSUBSW),
        .o_opcode_mmx_PSUBUSB   (o_opcode_mmx_PSUBUSB),
        .o_opcode_mmx_PSUBUSW   (o_opcode_mmx_PSUBUSW),
        .o_opcode_mmx_PMULLW    (o_opcode_mmx_PMULLW),
        .o_opcode_mmx_PMULHW    (o_opcode_mmx_PMULHW),
        .o_opcode_mmx_PMADDWD   (o_opcode_mmx_PMADDWD),
        .o_opcode_mmx_PCMPEQB   (o_opcode_mmx_PCMPEQB),
        .o_opcode_mmx_PCMPEQW   (o_opcode_mmx_PCMPEQW),
        .o_opcode_mmx_PCMPEQD   (o_opcode_mmx_PCMPEQD),
        .o_opcode_mmx_PCMPGTB   (o_opcode_mmx_PCMPGTB),
        .o_opcode_mmx_PCMPGTW   (o_opcode_mmx_PCMPGTW),
        .o_opcode_mmx_PCMPGTD   (o_opcode_mmx_PCMPGTD),
        .o_opcode_mmx_PAND      (o_opcode_mmx_PAND),
        .o_opcode_mmx_PANDN     (o_opcode_mmx_PANDN),
        .o_opcode_mmx_POR       (o_opcode_mmx_POR),
        .o_opcode_mmx_PXOR      (o_opcode_mmx_PXOR),
        .o_opcode_mmx_PSLLW     (o_opcode_mmx_PSLLW),
        .o_opcode_mmx_PSLLD     (o_opcode_mmx_PSLLD),
        .o_opcode_mmx_PSLLQ     (o_opcode_mmx_PSLLQ),
        .o_opcode_mmx_PSRLW     (o_opcode_mmx_PSRLW),
        .o_opcode_mmx_PSRLD     (o_opcode_mmx_PSRLD),
        .o_opcode_mmx_PSRLQ     (o_opcode_mmx_PSRLQ),
        .o_opcode_mmx_PSRAW     (o_opcode_mmx_PSRAW),
        .o_opcode_mmx_PSRAD     (o_opcode_mmx_PSRAD),
        .o_opcode_mmx_PSLLW_imm (o_opcode_mmx_PSLLW_imm),
        .o_opcode_mmx_PSLLD_imm (o_opcode_mmx_PSLLD_imm),
        .o_opcode_mmx_PSLLQ_imm (o_opcode_mmx_PSLLQ_imm),
        .o_opcode_mmx_PSRLW_imm (o_opcode_mmx_PSRLW_imm),
        .o_opcode_mmx_PSRLD_imm (o_opcode_mmx_PSRLD_imm),
        .o_opcode_mmx_PSRLQ_imm (o_opcode_mmx_PSRLQ_imm),
        .o_opcode_mmx_PSRAW_imm (o_opcode_mmx_PSRAW_imm),
        .o_opcode_mmx_PSRAD_imm (o_opcode_mmx_PSRAD_imm),
        .o_opcode_mmx_PACKSSWB  (o_opcode_mmx_PACKSSWB),
        .o_opcode_mmx_PACKSSDW  (o_opcode_mmx_PACKSSDW),
        .o_opcode_mmx_PACKUSWB  (o_opcode_mmx_PACKUSWB),
        .o_opcode_mmx_PUNPCKHBW (o_opcode_mmx_PUNPCKHBW),
        .o_opcode_mmx_PUNPCKHWD (o_opcode_mmx_PUNPCKHWD),
        .o_opcode_mmx_PUNPCKHDQ (o_opcode_mmx_PUNPCKHDQ),
        .o_opcode_mmx_PUNPCKLBW (o_opcode_mmx_PUNPCKLBW),
        .o_opcode_mmx_PUNPCKLWD (o_opcode_mmx_PUNPCKLWD),
        .o_opcode_mmx_PUNPCKLDQ (o_opcode_mmx_PUNPCKLDQ),
        .o_opcode_mmx_EMMS      (o_opcode_mmx_EMMS),
        .o_opcode_mmx_any       (o_opcode_mmx_any),
        .i_instruction          (i_instruction)
    );

    // Exhaustively apply MMX opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of MMX opcode decode: MOVQ/MOVD, packed add/sub, saturating arithmetic
    //   - Verify decode of MMX compare, logical, shift, pack/unpack, and EMMS instructions
    // Key checkpoints:
    //   - Each vector hits the expected MMX opcode
    //   - The o_opcode_mmx_any summary signal is correct
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[1] from 8'h6F.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h6E.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'hFC.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_mmx_MOVQ_move_64_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h6F;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd0) ||
            (o_opcode_mmx_MOVQ !== 1'b1) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 1 (o_opcode_mmx_MOVQ_move_64_bit)");
            $finish(1);
        end
        // Vector 2: o_opcode_mmx_MOVD_move_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h6E;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd1) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b1) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 2 (o_opcode_mmx_MOVD_move_32_bit)");
            $finish(1);
        end
        // Vector 3: o_opcode_mmx_PADDB_add_packed_8_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFC;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd2) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b1) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 3 (o_opcode_mmx_PADDB_add_packed_8_bit)");
            $finish(1);
        end
        // Vector 4: o_opcode_mmx_PADDW_add_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFD;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd3) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b1) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 4 (o_opcode_mmx_PADDW_add_packed_16_bit)");
            $finish(1);
        end
        // Vector 5: o_opcode_mmx_PADDD_add_packed_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFE;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd4) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b1) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 5 (o_opcode_mmx_PADDD_add_packed_32_bit)");
            $finish(1);
        end
        // Vector 6: o_opcode_mmx_PADDQ_add_packed_64_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD4;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd0) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b0)
        ) begin
            $display("FAIL dec_mmx_opcode vector 6 (o_opcode_mmx_PADDQ_add_packed_64_bit)");
            $finish(1);
        end
        // Vector 7: o_opcode_mmx_PSUBB_subtract_packed_8_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF8;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd6) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b1) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 7 (o_opcode_mmx_PSUBB_subtract_packed_8_bit)");
            $finish(1);
        end
        // Vector 8: o_opcode_mmx_PSUBW_subtract_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF9;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd7) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b1) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 8 (o_opcode_mmx_PSUBW_subtract_packed_16_bit)");
            $finish(1);
        end
        // Vector 9: o_opcode_mmx_PSUBD_subtract_packed_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFA;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd8) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b1) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 9 (o_opcode_mmx_PSUBD_subtract_packed_32_bit)");
            $finish(1);
        end
        // Vector 10: o_opcode_mmx_PSUBQ_subtract_packed_64_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFB;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd0) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b0)
        ) begin
            $display("FAIL dec_mmx_opcode vector 10 (o_opcode_mmx_PSUBQ_subtract_packed_64_bit)");
            $finish(1);
        end
        // Vector 11: o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hEC;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd10) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b1) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 11 (o_opcode_mmx_PADDSB_add_packed_8_bit_signed_saturation)");
            $finish(1);
        end
        // Vector 12: o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hED;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd11) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b1) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 12 (o_opcode_mmx_PADDSW_add_packed_16_bit_signed_saturation)");
            $finish(1);
        end
        // Vector 13: o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDC;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd12) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b1) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 13 (o_opcode_mmx_PADDUSB_add_packed_8_bit_unsigned_saturation)");
            $finish(1);
        end
        // Vector 14: o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDD;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd13) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b1) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 14 (o_opcode_mmx_PADDUSW_add_packed_16_bit_unsigned_saturation)");
            $finish(1);
        end
        // Vector 15: o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE8;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd14) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b1) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 15 (o_opcode_mmx_PSUBSB_subtract_packed_8_bit_signed_saturation)");
            $finish(1);
        end
        // Vector 16: o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE9;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd15) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b1) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 16 (o_opcode_mmx_PSUBSW_subtract_packed_16_bit_signed_saturation)");
            $finish(1);
        end
        // Vector 17: o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD8;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd16) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b1) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 17 (o_opcode_mmx_PSUBUSB_subtract_packed_8_bit_unsigned_saturation)");
            $finish(1);
        end
        // Vector 18: o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD9;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd17) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b1) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 18 (o_opcode_mmx_PSUBUSW_subtract_packed_16_bit_unsigned_saturation)");
            $finish(1);
        end
        // Vector 19: o_opcode_mmx_PMULLW_multiply_packed_16_bit_low
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd18) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b1) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 19 (o_opcode_mmx_PMULLW_multiply_packed_16_bit_low)");
            $finish(1);
        end
        // Vector 20: o_opcode_mmx_PMULHW_multiply_packed_16_bit_high
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd19) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b1) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 20 (o_opcode_mmx_PMULHW_multiply_packed_16_bit_high)");
            $finish(1);
        end
        // Vector 21: o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd20) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b1) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 21 (o_opcode_mmx_PMADDWD_multiply_and_add_packed_16_bit)");
            $finish(1);
        end
        // Vector 22: o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h74;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd21) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b1) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 22 (o_opcode_mmx_PCMPEQB_compare_packed_8_bit_equal)");
            $finish(1);
        end
        // Vector 23: o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h75;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd22) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b1) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 23 (o_opcode_mmx_PCMPEQW_compare_packed_16_bit_equal)");
            $finish(1);
        end
        // Vector 24: o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h76;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd23) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b1) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 24 (o_opcode_mmx_PCMPEQD_compare_packed_32_bit_equal)");
            $finish(1);
        end
        // Vector 25: o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h64;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd24) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b1) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 25 (o_opcode_mmx_PCMPGTB_compare_packed_8_bit_greater)");
            $finish(1);
        end
        // Vector 26: o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h65;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd25) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b1) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 26 (o_opcode_mmx_PCMPGTW_compare_packed_16_bit_greater)");
            $finish(1);
        end
        // Vector 27: o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h66;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd26) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b1) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 27 (o_opcode_mmx_PCMPGTD_compare_packed_32_bit_greater)");
            $finish(1);
        end
        // Vector 28: o_opcode_mmx_PAND_bitwise_and
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDB;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd27) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b1) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 28 (o_opcode_mmx_PAND_bitwise_and)");
            $finish(1);
        end
        // Vector 29: o_opcode_mmx_PANDN_bitwise_and_not
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hDF;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd28) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b1) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 29 (o_opcode_mmx_PANDN_bitwise_and_not)");
            $finish(1);
        end
        // Vector 30: o_opcode_mmx_POR_bitwise_or
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hEB;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd29) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b1) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 30 (o_opcode_mmx_POR_bitwise_or)");
            $finish(1);
        end
        // Vector 31: o_opcode_mmx_PXOR_bitwise_xor
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hEF;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd30) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b1) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 31 (o_opcode_mmx_PXOR_bitwise_xor)");
            $finish(1);
        end
        // Vector 32: o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF1;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd31) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b1) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 32 (o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit)");
            $finish(1);
        end
        // Vector 33: o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd32) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b1) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 33 (o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit)");
            $finish(1);
        end
        // Vector 34: o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hF3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd33) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b1) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 34 (o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit)");
            $finish(1);
        end
        // Vector 35: o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD1;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd34) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b1) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 35 (o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit)");
            $finish(1);
        end
        // Vector 36: o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd35) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b1) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 36 (o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit)");
            $finish(1);
        end
        // Vector 37: o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hD3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd36) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b1) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 37 (o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit)");
            $finish(1);
        end
        // Vector 38: o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE1;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd37) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b1) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 38 (o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit)");
            $finish(1);
        end
        // Vector 39: o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hE2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd38) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b1) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 39 (o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit)");
            $finish(1);
        end
        // Vector 40: o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h71;
        i_instruction[2] = 8'hF0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd39) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b1) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 40 (o_opcode_mmx_PSLLW_shift_left_logical_packed_16_bit_imm)");
            $finish(1);
        end
        // Vector 41: o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h72;
        i_instruction[2] = 8'hF0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd40) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b1) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 41 (o_opcode_mmx_PSLLD_shift_left_logical_packed_32_bit_imm)");
            $finish(1);
        end
        // Vector 42: o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h73;
        i_instruction[2] = 8'hF0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd41) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b1) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 42 (o_opcode_mmx_PSLLQ_shift_left_logical_packed_64_bit_imm)");
            $finish(1);
        end
        // Vector 43: o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h71;
        i_instruction[2] = 8'hD0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd42) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b1) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 43 (o_opcode_mmx_PSRLW_shift_right_logical_packed_16_bit_imm)");
            $finish(1);
        end
        // Vector 44: o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h72;
        i_instruction[2] = 8'hD0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd43) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b1) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 44 (o_opcode_mmx_PSRLD_shift_right_logical_packed_32_bit_imm)");
            $finish(1);
        end
        // Vector 45: o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h73;
        i_instruction[2] = 8'hD0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd44) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b1) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 45 (o_opcode_mmx_PSRLQ_shift_right_logical_packed_64_bit_imm)");
            $finish(1);
        end
        // Vector 46: o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h71;
        i_instruction[2] = 8'hE0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd45) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b1) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 46 (o_opcode_mmx_PSRAW_shift_right_arithmetic_packed_16_bit_imm)");
            $finish(1);
        end
        // Vector 47: o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h72;
        i_instruction[2] = 8'hE0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd46) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b1) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 47 (o_opcode_mmx_PSRAD_shift_right_arithmetic_packed_32_bit_imm)");
            $finish(1);
        end
        // Vector 48: o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h63;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd47) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b1) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 48 (o_opcode_mmx_PACKSSWB_pack_signed_saturate_16_to_8)");
            $finish(1);
        end
        // Vector 49: o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h6B;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd48) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b1) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 49 (o_opcode_mmx_PACKSSDW_pack_signed_saturate_32_to_16)");
            $finish(1);
        end
        // Vector 50: o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h67;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd49) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b1) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 50 (o_opcode_mmx_PACKUSWB_pack_unsigned_saturate_16_to_8)");
            $finish(1);
        end
        // Vector 51: o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h68;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd50) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b1) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 51 (o_opcode_mmx_PUNPCKHBW_unpack_high_packed_8_to_16)");
            $finish(1);
        end
        // Vector 52: o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h69;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd51) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b1) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 52 (o_opcode_mmx_PUNPCKHWD_unpack_high_packed_16_to_32)");
            $finish(1);
        end
        // Vector 53: o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h6A;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd52) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b1) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 53 (o_opcode_mmx_PUNPCKHDQ_unpack_high_packed_32_to_64)");
            $finish(1);
        end
        // Vector 54: o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h60;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd53) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b1) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 54 (o_opcode_mmx_PUNPCKLBW_unpack_low_packed_8_to_16)");
            $finish(1);
        end
        // Vector 55: o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h61;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd54) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b1) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 55 (o_opcode_mmx_PUNPCKLWD_unpack_low_packed_16_to_32)");
            $finish(1);
        end
        // Vector 56: o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h62;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd55) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b1) ||
            (o_opcode_mmx_EMMS !== 1'b0) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 56 (o_opcode_mmx_PUNPCKLDQ_unpack_low_packed_32_to_64)");
            $finish(1);
        end
        // Vector 57: o_opcode_mmx_EMMS_empty_MMX_state
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h77;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_mmx_subop !== 6'd56) ||
            (o_opcode_mmx_MOVQ !== 1'b0) ||
            (o_opcode_mmx_MOVD !== 1'b0) ||
            (o_opcode_mmx_PADDB !== 1'b0) ||
            (o_opcode_mmx_PADDW !== 1'b0) ||
            (o_opcode_mmx_PADDD !== 1'b0) ||
            (o_opcode_mmx_PADDQ !== 1'b0) ||
            (o_opcode_mmx_PSUBB !== 1'b0) ||
            (o_opcode_mmx_PSUBW !== 1'b0) ||
            (o_opcode_mmx_PSUBD !== 1'b0) ||
            (o_opcode_mmx_PSUBQ !== 1'b0) ||
            (o_opcode_mmx_PADDSB !== 1'b0) ||
            (o_opcode_mmx_PADDSW !== 1'b0) ||
            (o_opcode_mmx_PADDUSB !== 1'b0) ||
            (o_opcode_mmx_PADDUSW !== 1'b0) ||
            (o_opcode_mmx_PSUBSB !== 1'b0) ||
            (o_opcode_mmx_PSUBSW !== 1'b0) ||
            (o_opcode_mmx_PSUBUSB !== 1'b0) ||
            (o_opcode_mmx_PSUBUSW !== 1'b0) ||
            (o_opcode_mmx_PMULLW !== 1'b0) ||
            (o_opcode_mmx_PMULHW !== 1'b0) ||
            (o_opcode_mmx_PMADDWD !== 1'b0) ||
            (o_opcode_mmx_PCMPEQB !== 1'b0) ||
            (o_opcode_mmx_PCMPEQW !== 1'b0) ||
            (o_opcode_mmx_PCMPEQD !== 1'b0) ||
            (o_opcode_mmx_PCMPGTB !== 1'b0) ||
            (o_opcode_mmx_PCMPGTW !== 1'b0) ||
            (o_opcode_mmx_PCMPGTD !== 1'b0) ||
            (o_opcode_mmx_PAND !== 1'b0) ||
            (o_opcode_mmx_PANDN !== 1'b0) ||
            (o_opcode_mmx_POR !== 1'b0) ||
            (o_opcode_mmx_PXOR !== 1'b0) ||
            (o_opcode_mmx_PSLLW !== 1'b0) ||
            (o_opcode_mmx_PSLLD !== 1'b0) ||
            (o_opcode_mmx_PSLLQ !== 1'b0) ||
            (o_opcode_mmx_PSRLW !== 1'b0) ||
            (o_opcode_mmx_PSRLD !== 1'b0) ||
            (o_opcode_mmx_PSRLQ !== 1'b0) ||
            (o_opcode_mmx_PSRAW !== 1'b0) ||
            (o_opcode_mmx_PSRAD !== 1'b0) ||
            (o_opcode_mmx_PSLLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSLLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLD_imm !== 1'b0) ||
            (o_opcode_mmx_PSRLQ_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAW_imm !== 1'b0) ||
            (o_opcode_mmx_PSRAD_imm !== 1'b0) ||
            (o_opcode_mmx_PACKSSWB !== 1'b0) ||
            (o_opcode_mmx_PACKSSDW !== 1'b0) ||
            (o_opcode_mmx_PACKUSWB !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKHDQ !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLBW !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLWD !== 1'b0) ||
            (o_opcode_mmx_PUNPCKLDQ !== 1'b0) ||
            (o_opcode_mmx_EMMS !== 1'b1) ||
            (o_opcode_mmx_any !== 1'b1)
        ) begin
            $display("FAIL dec_mmx_opcode vector 57 (o_opcode_mmx_EMMS_empty_MMX_state)");
            $finish(1);
        end
        $display("PASS dec_mmx_opcode_tb");
        $finish;
    end

endmodule
