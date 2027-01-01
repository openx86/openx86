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
//  File       : dec_x86_opcode_486.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction-class decode table for the 80486 instruction extensions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_BSWAP, o_opcode_x86_CMPXCHG,
//  o_opcode_x86_CPUID, o_opcode_x86_INVD, o_opcode_x86_INVLPG,
//  o_opcode_x86_WBINVD, o_opcode_x86_XADD, among others.
//
//  Continuous assignments include o_opcode_x86_BSWAP = is_0f_opcode &
//  instr_b1_bits_7_3_eq_19; o_opcode_x86_UD2 = is_0f_opcode & instr_b1_eq_0b;
//  o_opcode_x86_CMPXCHG = is_0f_opcode & instr_b1_bits_7_1_eq_58;
//  o_opcode_x86_XADD = is_0f_opcode & instr_b1_bits_7_1_eq_60;
//  o_opcode_x86_INVD = is_0f_opcode & instr_b1_eq_08.
// ============================================================================

module dec_x86_opcode_486 (
    output logic              o_opcode_x86_BSWAP,    // byte_swap
    output logic              o_opcode_x86_CMPXCHG,  // compare_and_exchange
    output logic              o_opcode_x86_CPUID,    // CPU_identification
    output logic              o_opcode_x86_INVD,     // invalidate_cache
    output logic              o_opcode_x86_INVLPG,   // invalidate_TLB_entry
    output logic              o_opcode_x86_WBINVD,   // writeback_and_invalidate_data_cache
    output logic              o_opcode_x86_XADD,     // exchange_and_add
    output logic              o_opcode_x86_UD2,      // undefined_instruction
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // 80486 new instructions

    // Instruction field comparisons.
    wire logic instr_b1_eq_01          = (i_instruction[1][ 7: 0] == 8'b0000_0001);
    wire logic instr_b1_eq_08          = (i_instruction[1][ 7: 0] == 8'b0000_1000);
    wire logic instr_b1_eq_09          = (i_instruction[1][ 7: 0] == 8'b0000_1001);
    wire logic instr_b1_eq_0b          = (i_instruction[1][ 7: 0] == 8'b0000_1011);
    wire logic instr_b1_eq_a2          = (i_instruction[1][ 7: 0] == 8'b1010_0010);
    wire logic instr_b1_bits_7_1_eq_58 = (i_instruction[1][ 7: 1] == 7'b1011_000);
    wire logic instr_b1_bits_7_1_eq_60 = (i_instruction[1][ 7: 1] == 7'b1100_000);
    wire logic instr_b1_bits_7_3_eq_19 = (i_instruction[1][ 7: 3] == 5'b1100_1);
    wire logic instr_b2_bits_5_3_eq_7  = (i_instruction[2][ 5: 3] == 3'b111);
    wire logic instr_b2_bits_7_6_ne_3  = (i_instruction[2][ 7: 6] != 2'b11);

    // Shared two-byte escape predicate.
    wire logic is_0f_opcode = (i_instruction[0][ 7: 0] == 8'b0000_1111);

    // ============================================================
    // Data transfer and conversion
    // ============================================================
    assign o_opcode_x86_BSWAP = is_0f_opcode & instr_b1_bits_7_3_eq_19; // byte_swap

    // ============================================================
    // Bounds and processor control
    // ============================================================
    assign o_opcode_x86_UD2 = is_0f_opcode & instr_b1_eq_0b; // undefined_instruction

    // ============================================================
    // Atomic instructions
    // ============================================================
    assign o_opcode_x86_CMPXCHG = is_0f_opcode & instr_b1_bits_7_1_eq_58; // compare_and_exchange
    assign o_opcode_x86_XADD    = is_0f_opcode & instr_b1_bits_7_1_eq_60; // exchange_and_add

    // ============================================================
    // Cache and translation control
    // ============================================================
    assign o_opcode_x86_INVD   = is_0f_opcode & instr_b1_eq_08; // invalidate_cache
    assign o_opcode_x86_INVLPG = is_0f_opcode & instr_b1_eq_01 & instr_b2_bits_7_6_ne_3 & instr_b2_bits_5_3_eq_7; // invalidate_TLB_entry
    assign o_opcode_x86_WBINVD = is_0f_opcode & instr_b1_eq_09; // writeback_and_invalidate_data_cache

    // ============================================================
    // Processor identification and counters
    // ============================================================
    assign o_opcode_x86_CPUID = is_0f_opcode & instr_b1_eq_a2; // CPU_identification

endmodule
