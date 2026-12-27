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
//  File        : dec_x86_opcode_386.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x86_opcode_386 module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Instruction-class decode table for the 80386 32-bit instruction
//  extensions.
// ============================================================================

module dec_x86_opcode_386 (
    output logic                o_opcode_x86_BSF,                   // bit_scan_forward
    output logic                o_opcode_x86_BSR,                   // bit_scan_reverse
    output logic                o_opcode_x86_BT_reg_mem_with_imm,
    output logic                o_opcode_x86_BT_reg_mem_with_reg,
    output logic                o_opcode_x86_BTC_reg_mem_with_imm,
    output logic                o_opcode_x86_BTC_reg_mem_with_reg,
    output logic                o_opcode_x86_BTR_reg_mem_with_imm,
    output logic                o_opcode_x86_BTR_reg_mem_with_reg,
    output logic                o_opcode_x86_BTS_reg_mem_with_imm,
    output logic                o_opcode_x86_BTS_reg_mem_with_reg,
    output logic                o_opcode_x86_CDQ,                   // convert_double_word_to_quad_word
    output logic                o_opcode_x86_CWDE,                  // convert_word_to_double
    output logic                o_opcode_x86_Jcc_near,              // jump_if_cond_is_met
    output logic                o_opcode_x86_LFS,                   // load_pointer_to_FS
    output logic                o_opcode_x86_LGS,                   // load_pointer_to_GS
    output logic                o_opcode_x86_LSS,                   // load_pointer_to_SS
    output logic                o_opcode_x86_MOVSX_reg_mem_to_reg,  // move_with_sign_extend
    output logic                o_opcode_x86_MOVZX_reg_mem_to_reg,  // move_with_zero_extend
    output logic                o_opcode_x86_MOV_CR_from_reg,
    output logic                o_opcode_x86_MOV_reg_from_CR,
    output logic                o_opcode_x86_MOV_DR_from_reg,
    output logic                o_opcode_x86_MOV_reg_from_DR,
    output logic                o_opcode_x86_MOV_TR_from_reg,
    output logic                o_opcode_x86_MOV_reg_from_TR,
    output logic                o_opcode_x86_POP_sreg_3,
    output logic                o_opcode_x86_PUSH_sreg_3,
    output logic                o_opcode_x86_SETcc,                 // byte_set_on_condition
    output logic                o_opcode_x86_SHLD_reg_mem_by_imm,
    output logic                o_opcode_x86_SHLD_reg_mem_by_CL,
    output logic                o_opcode_x86_SHRD_reg_mem_by_imm,
    output logic                o_opcode_x86_SHRD_reg_mem_by_CL,
    output logic                o_opcode_x86_IMUL_reg_with_reg_mem,
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    // 80386 new instructions

    // Shared two-byte escape / 0F BA bit-test group predicate.
    logic is_0f_opcode;
    logic is_0fba_opcode;
    assign is_0f_opcode   = (i_instruction[0][ 7: 0] == 8'b0000_1111);
    assign is_0fba_opcode = is_0f_opcode & (i_instruction[1][ 7: 0] == 8'b1011_1010);

    assign o_opcode_x86_BSF = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_1100); // bit_scan_forward
    assign o_opcode_x86_BSR = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_1101); // bit_scan_reverse

    assign o_opcode_x86_BT_reg_mem_with_imm = is_0fba_opcode & (i_instruction[2][5: 3] == 3'b100);
    assign o_opcode_x86_BT_reg_mem_with_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_0011);

    assign o_opcode_x86_BTC_reg_mem_with_imm = is_0fba_opcode & (i_instruction[2][5: 3] == 3'b111);
    assign o_opcode_x86_BTC_reg_mem_with_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_1011);

    assign o_opcode_x86_BTR_reg_mem_with_imm = is_0fba_opcode & (i_instruction[2][5: 3] == 3'b110);
    assign o_opcode_x86_BTR_reg_mem_with_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_0011);

    assign o_opcode_x86_BTS_reg_mem_with_imm = is_0fba_opcode & (i_instruction[2][5: 3] == 3'b101);
    assign o_opcode_x86_BTS_reg_mem_with_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_1011);

    assign o_opcode_x86_CDQ  = (i_instruction[0][7: 0] == 8'b1001_1001); // convert_double_word_to_quad_word
    assign o_opcode_x86_CWDE = (i_instruction[0][7: 0] == 8'b1001_1000); // convert_word_to_double

    assign o_opcode_x86_Jcc_near = is_0f_opcode & (i_instruction[1][7: 4] == 4'b1000); // jump_if_cond_is_met

    assign o_opcode_x86_LFS = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_0100); // load_pointer_to_FS
    assign o_opcode_x86_LGS = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_0101); // load_pointer_to_GS
    assign o_opcode_x86_LSS = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1011_0010); // load_pointer_to_SS

    assign o_opcode_x86_MOVSX_reg_mem_to_reg = is_0f_opcode & (i_instruction[1][7: 1] == 7'b1011_111); // move_with_sign_extend
    assign o_opcode_x86_MOVZX_reg_mem_to_reg = is_0f_opcode & (i_instruction[1][7: 1] == 7'b1011_011); // move_with_zero_extend
    // Distinguish 0F B6 (byte→r32) vs 0F B7 (word→r32) via instruction[1][0] for EXU.

    assign o_opcode_x86_MOV_CR_from_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0010);
    assign o_opcode_x86_MOV_reg_from_CR = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0000);
    assign o_opcode_x86_MOV_DR_from_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0011);
    assign o_opcode_x86_MOV_reg_from_DR = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0001);
    assign o_opcode_x86_MOV_TR_from_reg = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0110);
    assign o_opcode_x86_MOV_reg_from_TR = is_0f_opcode & (i_instruction[1][7: 0] == 8'b0010_0100);

    assign o_opcode_x86_POP_sreg_3  = is_0f_opcode & (i_instruction[1][7: 6] == 2'b10) & (i_instruction[1][5: 4] == 2'b10) & (i_instruction[1][2: 0] == 3'b001);
    assign o_opcode_x86_PUSH_sreg_3 = is_0f_opcode & (i_instruction[1][7: 6] == 2'b10) & (i_instruction[1][5: 4] == 2'b10) & (i_instruction[1][2: 0] == 3'b000);

    assign o_opcode_x86_SETcc = is_0f_opcode & (i_instruction[1][7: 4] == 4'b1001) & (i_instruction[2][5: 3] == 3'b000); // byte_set_on_condition

    assign o_opcode_x86_SHLD_reg_mem_by_imm = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_0100);
    assign o_opcode_x86_SHLD_reg_mem_by_CL  = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_0101);

    assign o_opcode_x86_SHRD_reg_mem_by_imm = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_1100);
    assign o_opcode_x86_SHRD_reg_mem_by_CL  = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_1101);

    assign o_opcode_x86_IMUL_reg_with_reg_mem = is_0f_opcode & (i_instruction[1][7: 0] == 8'b1010_1111);

endmodule
