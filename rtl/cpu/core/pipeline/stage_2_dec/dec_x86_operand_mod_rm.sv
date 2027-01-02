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
//  File       : dec_x86_operand_mod_rm.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Decodes the ModRM byte into segment, base, index and register-field
//  selections.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_mod, i_rm, i_w_present, i_w,
//  i_address_size_32 and i_operand_size_32.
//
//  The output interface includes o_seg_reg_index, o_base_reg_valid,
//  o_base_reg_index, o_index_reg_valid, o_index_reg_index, o_gpr_reg_valid,
//  o_gpr_reg_index, among others.
//
//  Continuous assignments include o_seg_reg_index = segment_reg_index_DS ?
//  `index_reg_seg__DS : segment_reg_index_SS ? `index_reg_seg__SS : 3'b0;
//  o_sib_present = default_operation_size_32 & ~mod_11 & rm_100;
//  o_base_reg_valid = base_reg_size_16 | base_reg_size_32; o_index_reg_index =
//  index_mod_xx__SI ? `index_reg_gpr__SI : index_mod_xx__DI ?
//  `index_reg_gpr__DI : 3'b0; o_index_reg_valid = index_reg_size_16 |
//  index_reg_size_32.
//
//  Decode the ModR/M byte (with optional SIB) into 16-bit or 32-bit
//  effective-address fields.
//
//  Decode the ModR/M byte (with optional SIB) into 16-bit or 32-bit
//  effective-address fields.
//
//  Interface control equations include o_gpr_reg_valid = mod_11.
// ============================================================================

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
6.2.3.2 ENCODING OF THE GENERAL
REGISTER (reg) FIELD
The general register is specified by the reg field,
which may appear in the primary opcode bytes, or as
the reg field of the ``mod r/m'' byte, or as the r/m
field of the ``mod r/m'' byte.

6.2.3.3 ENCODING OF THE SEGMENT
REGISTER (sreg) FIELD
The sreg field in certain instructions is a 2-bit field
allowing one of the four 80286 segment registers to
be specified. The sreg field in other instructions is a
3-bit field, allowing the Intel486 DX FS and GS segment
registers to be specified.
2-Bit sreg2 Field

6.2.3.4 ENCODING OF ADDRESS MODE
Except for special instructions, such as PUSH or
POP, where the addressing mode is pre-determined,
the addressing mode for the current instruction is
specified by addressing bytes following the primary
opcode. The primary addressing byte is the ``mod
r/m'' byte, and a second byte of addressing information,
the ``s-i-b'' (scale-index-base byte) is specified
when using 32-bit addressing ``mod1 or 10.
When the sib byte is present, the 32-bit addressing
// Functional block: Decode the ModR/M byte (with optional SIB) into 16-bit or 32-bit effective-address fields.
mode is a function of the mod, ss, index, fields.
also contains three bits (shown as TTT in Figure 6-1)
sometimes used as an extension of the primary opcode.
The three bits, however, may also be used as
a register field (reg).
When calculating an effective address, either 16-bit
addressing or 32-bit addressing is used. 16-bit addressing
uses 16-bit address components to calculate
the effective address while 32-bit addressing
uses 32-bit address components to calculate the effective
address. When 16-bit addressing is used, the
``mod r/m'' byte is interpreted as a 16-bit addressing
mode specifier. When 32-bit addressing is used, the
``mod r/m'' byte is interpreted as a 32-bit addressing
mode specifier.
Tables on the following three pages define all encodings
of all 16-bit addressing modes and 32-bit
addressing modes.
*/

`include "openx86_defs.h.sv"

module dec_x86_operand_mod_rm (
    // ModR/M inputs: mod/rm + W + address/operand size produce addressing components and displacement width
    input  logic [1: 0] i_mod, // Mod
    input  logic [2: 0] i_rm, // Rm
    input  logic        i_w_present, // Write present
    input  logic        i_w, // Write
    // Address size (CS.D XOR 0x67) — SIB / base / disp form
    input  logic        i_address_size_32, // Address size 32
    // Operand size (CS.D XOR 0x66) — mod=11 GPR width
    input  logic        i_operand_size_32, // Operand size 32
    output logic [2: 0] o_seg_reg_index, // Segment register index
    output logic        o_base_reg_valid, // Indicates a valid base register transfer
    output logic [2: 0] o_base_reg_index, // Base register index
    output logic        o_index_reg_valid, // Indicates a valid index register transfer
    output logic [2: 0] o_index_reg_index, // Index register index
    output logic        o_gpr_reg_valid, // Indicates a valid general-purpose register register transfer
    output logic [2: 0] o_gpr_reg_index, // General-purpose register register index
    output logic [2: 0] o_gpr_reg_bit_width, // General-purpose register register bit width
    output logic        o_disp_present, // Displacement present
    output logic        o_disp_size_8b, // Displacement size 8b
    output logic        o_disp_size_16b, // Displacement size 16b
    output logic        o_disp_size_32b, // Displacement size 32b
    output logic        o_sib_present // Sib present
);

    // When o_sib_present=1 (32-bit addressing with rm=100), a SIB byte follows, so the base/index/seg outputs here are only partially valid

    wire logic rm_000 = (i_rm == 3'b000);
    wire logic rm_001 = (i_rm == 3'b001);
    wire logic rm_010 = (i_rm == 3'b010);
    wire logic rm_011 = (i_rm == 3'b011);
    wire logic rm_100 = (i_rm == 3'b100);
    wire logic rm_101 = (i_rm == 3'b101);
    wire logic rm_110 = (i_rm == 3'b110);
    wire logic rm_111 = (i_rm == 3'b111);

    wire logic rm_bp_pair         = rm_010 | rm_011;
    wire logic rm_bp_base_group   = rm_bp_pair | rm_110;
    wire logic rm_ds16_disp_group = rm_000 | rm_001 | rm_100 | rm_101 | rm_111;
    wire logic rm_ds16_all_group  = rm_ds16_disp_group | rm_110;

    wire logic mod_00                    = (i_mod == 2'b00);
    wire logic mod_01                    = (i_mod == 2'b01);
    wire logic mod_10                    = (i_mod == 2'b10);
    wire logic mod_11                    = (i_mod == 2'b11);
    wire logic default_operation_size_16 = ~i_address_size_32;
    wire logic default_operation_size_32 = i_address_size_32;
    wire logic operand_size_16           = ~i_operand_size_32;
    wire logic operand_size_32           = i_operand_size_32;

    // segment register

    wire logic mod_00_DS_16_bit     = mod_00 & rm_ds16_all_group;
    wire logic mod_01_DS_16_bit     = mod_01 & rm_ds16_disp_group;
    wire logic mod_10_DS_16_bit     = mod_10 & rm_ds16_disp_group;
    wire logic mod_00_SS_16_bit     = mod_00 & rm_bp_pair;
    wire logic mod_01_SS_16_bit     = mod_01 & rm_bp_base_group;
    wire logic mod_10_SS_16_bit     = mod_10 & rm_bp_base_group;
    wire logic mod_00_DS_32_bit     = mod_00;
    wire logic mod_01_DS_32_bit     = mod_01 & ~rm_101;
    wire logic mod_10_DS_32_bit     = mod_10 & ~rm_101;
    wire logic mod_00_SS_32_bit     = 1'b0;
    wire logic mod_01_SS_32_bit     = mod_01 & rm_101;
    wire logic mod_10_SS_32_bit     = mod_10 & rm_101;
    wire logic DS_16_bit            = mod_00_DS_16_bit | mod_01_DS_16_bit | mod_10_DS_16_bit;
    wire logic SS_16_bit            = mod_00_SS_16_bit | mod_01_SS_16_bit | mod_10_SS_16_bit;
    wire logic DS_32_bit            = mod_00_DS_32_bit | mod_01_DS_32_bit | mod_10_DS_32_bit;
    wire logic SS_32_bit            = mod_00_SS_32_bit | mod_01_SS_32_bit | mod_10_SS_32_bit;
    wire logic segment_reg_index_DS = (default_operation_size_16 & DS_16_bit) |
                                  (default_operation_size_32 & DS_32_bit);
    wire logic segment_reg_index_SS = (default_operation_size_16 & SS_16_bit) |
                                  (default_operation_size_32 & SS_32_bit);

    // Default segment: DS for most addressing modes; SS for BP-based stack frames
    assign o_seg_reg_index =
        segment_reg_index_DS ? `index_reg_seg__DS :
        segment_reg_index_SS ? `index_reg_seg__SS :
        3'b0;

    // scale-index-base is present
    assign o_sib_present = default_operation_size_32 & ~mod_11 & rm_100;

    // base register

    wire logic base_mod_xx_BX = ~mod_11 & (rm_000 | rm_001 | rm_111);
    wire logic base_mod_00_BP = mod_00_SS_16_bit;
    wire logic base_mod_01_BP = mod_01_SS_16_bit;
    wire logic base_mod_10_BP = mod_10_SS_16_bit;
    wire logic base_16_BX     = default_operation_size_16 & base_mod_xx_BX;
    wire logic base_16_BP     = default_operation_size_16 &
                        (base_mod_00_BP | base_mod_01_BP | base_mod_10_BP);

    // 32-bit non-SIB: r/m is the base (rm=100 → SIB; mod=00 rm=101 → disp32 only)
    wire logic base_32_EAX = default_operation_size_32 & ~mod_11 & rm_000;
    wire logic base_32_ECX = default_operation_size_32 & ~mod_11 & rm_001;
    wire logic base_32_EDX = default_operation_size_32 & ~mod_11 & rm_010;
    wire logic base_32_EBX = default_operation_size_32 & ~mod_11 & rm_011;
    wire logic base_32_ESP = 1'b0; // ESP only via SIB
    wire logic base_32_EBP = default_operation_size_32 & (mod_01 | mod_10) & rm_101;
    wire logic base_32_ESI = default_operation_size_32 & ~mod_11 & rm_110;
    wire logic base_32_EDI = default_operation_size_32 & ~mod_11 & rm_111;

    // 16-bit: BX/BP; 32-bit: EAX..EDI (non-SIB)
    assign o_base_reg_index =
        base_16_BX  ? `index_reg_gpr__BX :
        base_16_BP  ? `index_reg_gpr__BP :
        base_32_EAX ? `index_reg_gpr_EAX :
        base_32_ECX ? `index_reg_gpr_ECX :
        base_32_EDX ? `index_reg_gpr_EDX :
        base_32_EBX ? `index_reg_gpr_EBX :
        base_32_ESP ? `index_reg_gpr_ESP :
        base_32_EBP ? `index_reg_gpr_EBP :
        base_32_ESI ? `index_reg_gpr_ESI :
        base_32_EDI ? `index_reg_gpr_EDI :
        3'b0;

    wire logic base_reg_size_16 = default_operation_size_16 & (base_16_BX | base_16_BP);
    wire logic base_reg_size_32 = default_operation_size_32 & (
        base_32_EAX | base_32_ECX | base_32_EDX | base_32_EBX |
        base_32_ESP | base_32_EBP | base_32_ESI | base_32_EDI);
    assign o_base_reg_valid     = base_reg_size_16 | base_reg_size_32;

    // index register — 16-bit SI/DI only here; 32-bit scaled index comes from SIB

    wire logic index_mod_xx__SI = default_operation_size_16 & ~mod_11 & (rm_000 | rm_010 | rm_100);
    wire logic index_mod_xx__DI = default_operation_size_16 & ~mod_11 & (rm_001 | rm_011 | rm_101);

    // 16-bit addressing: index component SI/DI (32-bit non-SIB has no separate index)
    assign o_index_reg_index =
        index_mod_xx__SI ? `index_reg_gpr__SI :
        index_mod_xx__DI ? `index_reg_gpr__DI :
        3'b0;

    wire logic index_reg_size_16 = default_operation_size_16 & (index_mod_xx__SI | index_mod_xx__DI);
    wire logic index_reg_size_32 = 1'b0;
    assign o_index_reg_valid     = index_reg_size_16 | index_reg_size_32;

    // displacement_length
    assign o_disp_size_8b  = mod_01;
    assign o_disp_size_16b = default_operation_size_16 & ((mod_00 & rm_110) | mod_10);
    assign o_disp_size_32b = default_operation_size_32 & ((mod_00 & rm_101) | mod_10);
    assign o_disp_present  = o_disp_size_8b | o_disp_size_16b | o_disp_size_32b;

    // general purpose register
    assign o_gpr_reg_valid = mod_11;
    assign o_gpr_reg_index = i_rm;

    // refer to 6.2.3.2 ENCODING OF THE GENERAL REGISTER (reg) FIELD
    // The general register is specified by the reg field,
    // which may appear in the primary opcode bytes, or as
    // the reg field of the ``mod r/m'' byte, or as the r/m
    // field of the ``mod r/m'' byte.

    wire logic gpr_reg_bit_width__8 = i_w_present ? (~i_w) : 1'b0;
    wire logic gpr_reg_bit_width_16 = i_w_present ? (i_w & operand_size_16) : operand_size_16;
    wire logic gpr_reg_bit_width_32 = i_w_present ? (i_w & operand_size_32) : operand_size_32;
    // mod=11: the r/m field directly encodes a general-purpose register and its width
    assign o_gpr_reg_bit_width =
        gpr_reg_bit_width__8 ? `bit_width_gpr__8 :
        gpr_reg_bit_width_16 ? `bit_width_gpr_16 :
        gpr_reg_bit_width_32 ? `bit_width_gpr_32 :
        `bit_width_gpr__0;

endmodule
