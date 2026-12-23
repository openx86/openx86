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
//  File        : dec_x86_opcode_386_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_386
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_386, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of 386-generation x86 opcode decode (bit operations and conversion)
//    - Verify decode of BSF/BSR/BT/BTC/BTR/BTS, CDQ/CWDE, Jcc, and LFS/LGS/LSS
//  Test Flow:
//    1. Apply 386 instruction vectors one at a time
//    2. Compare hit flags for each extended instruction
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected opcode
//    - No omissions or false positives
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_386_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_BSF_bit_scan_forward;
    logic o_opcode_x86_BSR_bit_scan_reverse;
    logic o_opcode_x86_BT_reg_mem_with_imm;
    logic o_opcode_x86_BT_reg_mem_with_reg;
    logic o_opcode_x86_BTC_reg_mem_with_imm;
    logic o_opcode_x86_BTC_reg_mem_with_reg;
    logic o_opcode_x86_BTR_reg_mem_with_imm;
    logic o_opcode_x86_BTR_reg_mem_with_reg;
    logic o_opcode_x86_BTS_reg_mem_with_imm;
    logic o_opcode_x86_BTS_reg_mem_with_reg;
    logic o_opcode_x86_CDQ_convert_double_word_to_quad_word;
    logic o_opcode_x86_CWDE_convert_word_to_double;
    logic o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp;
    logic o_opcode_x86_LFS_load_pointer_to_FS;
    logic o_opcode_x86_LGS_load_pointer_to_GS;
    logic o_opcode_x86_LSS_load_pointer_to_SS;
    logic o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg;
    logic o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg;
    logic o_opcode_x86_MOV_CR_from_reg;
    logic o_opcode_x86_MOV_reg_from_CR;
    logic o_opcode_x86_MOV_DR_from_reg;
    logic o_opcode_x86_MOV_reg_from_DR;
    logic o_opcode_x86_MOV_TR_from_reg;
    logic o_opcode_x86_MOV_reg_from_TR;
    logic o_opcode_x86_POP_sreg_3;
    logic o_opcode_x86_PUSH_sreg_3;
    logic o_opcode_x86_SETcc_byte_set_on_condition;
    logic o_opcode_x86_SHLD_reg_mem_by_imm;
    logic o_opcode_x86_SHLD_reg_mem_by_CL;
    logic o_opcode_x86_SHRD_reg_mem_by_imm;
    logic o_opcode_x86_SHRD_reg_mem_by_CL;
    logic o_opcode_x86_IMUL_reg_with_reg_mem;

    dec_x86_opcode_386 u_dut (
        .o_opcode_x86_BSF_bit_scan_forward                       (o_opcode_x86_BSF_bit_scan_forward),
        .o_opcode_x86_BSR_bit_scan_reverse                       (o_opcode_x86_BSR_bit_scan_reverse),
        .o_opcode_x86_BT_reg_mem_with_imm                        (o_opcode_x86_BT_reg_mem_with_imm),
        .o_opcode_x86_BT_reg_mem_with_reg                        (o_opcode_x86_BT_reg_mem_with_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm                       (o_opcode_x86_BTC_reg_mem_with_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg                       (o_opcode_x86_BTC_reg_mem_with_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm                       (o_opcode_x86_BTR_reg_mem_with_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg                       (o_opcode_x86_BTR_reg_mem_with_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm                       (o_opcode_x86_BTS_reg_mem_with_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg                       (o_opcode_x86_BTS_reg_mem_with_reg),
        .o_opcode_x86_CDQ_convert_double_word_to_quad_word       (o_opcode_x86_CDQ_convert_double_word_to_quad_word),
        .o_opcode_x86_CWDE_convert_word_to_double                (o_opcode_x86_CWDE_convert_word_to_double),
        .o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp          (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp),
        .o_opcode_x86_LFS_load_pointer_to_FS                     (o_opcode_x86_LFS_load_pointer_to_FS),
        .o_opcode_x86_LGS_load_pointer_to_GS                     (o_opcode_x86_LGS_load_pointer_to_GS),
        .o_opcode_x86_LSS_load_pointer_to_SS                     (o_opcode_x86_LSS_load_pointer_to_SS),
        .o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg),
        .o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg),
        .o_opcode_x86_MOV_CR_from_reg                            (o_opcode_x86_MOV_CR_from_reg),
        .o_opcode_x86_MOV_reg_from_CR                            (o_opcode_x86_MOV_reg_from_CR),
        .o_opcode_x86_MOV_DR_from_reg                            (o_opcode_x86_MOV_DR_from_reg),
        .o_opcode_x86_MOV_reg_from_DR                            (o_opcode_x86_MOV_reg_from_DR),
        .o_opcode_x86_MOV_TR_from_reg                            (o_opcode_x86_MOV_TR_from_reg),
        .o_opcode_x86_MOV_reg_from_TR                            (o_opcode_x86_MOV_reg_from_TR),
        .o_opcode_x86_POP_sreg_3                                 (o_opcode_x86_POP_sreg_3),
        .o_opcode_x86_PUSH_sreg_3                                (o_opcode_x86_PUSH_sreg_3),
        .o_opcode_x86_SETcc_byte_set_on_condition                (o_opcode_x86_SETcc_byte_set_on_condition),
        .o_opcode_x86_SHLD_reg_mem_by_imm                        (o_opcode_x86_SHLD_reg_mem_by_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL                         (o_opcode_x86_SHLD_reg_mem_by_CL),
        .o_opcode_x86_SHRD_reg_mem_by_imm                        (o_opcode_x86_SHRD_reg_mem_by_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL                         (o_opcode_x86_SHRD_reg_mem_by_CL),
        .o_opcode_x86_IMUL_reg_with_reg_mem                      (o_opcode_x86_IMUL_reg_with_reg_mem),
        .i_instruction                                           (i_instruction)
    );

    // Exhaustively apply 386-era x86 opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of 386-generation x86 opcode decode (bit operations and conversion)
    //   - Verify decode of BSF/BSR/BT/BTC/BTR/BTS, CDQ/CWDE, Jcc, and LFS/LGS/LSS
    // Key checkpoints:
    //   - Each vector hits the expected opcode
    //   - No omissions or false positives
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[1] from 8'hBC.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'hBD.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'hBA.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x86_BSF_bit_scan_forward
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBC;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b1) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 1 (o_opcode_x86_BSF_bit_scan_forward)");
            $finish(1);
        end
        // Vector 2: o_opcode_x86_BSR_bit_scan_reverse
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBD;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b1) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 2 (o_opcode_x86_BSR_bit_scan_reverse)");
            $finish(1);
        end
        // Vector 3: o_opcode_x86_BT_reg_mem_with_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBA;
        i_instruction[2] = 8'h20;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b1) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 3 (o_opcode_x86_BT_reg_mem_with_imm)");
            $finish(1);
        end
        // Vector 4: o_opcode_x86_BT_reg_mem_with_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hA3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b1) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 4 (o_opcode_x86_BT_reg_mem_with_reg)");
            $finish(1);
        end
        // Vector 5: o_opcode_x86_BTC_reg_mem_with_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBA;
        i_instruction[2] = 8'hFF;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b1) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 5 (o_opcode_x86_BTC_reg_mem_with_imm)");
            $finish(1);
        end
        // Vector 6: o_opcode_x86_BTC_reg_mem_with_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBB;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b1) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 6 (o_opcode_x86_BTC_reg_mem_with_reg)");
            $finish(1);
        end
        // Vector 7: o_opcode_x86_BTR_reg_mem_with_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b1) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 7 (o_opcode_x86_BTR_reg_mem_with_reg)");
            $finish(1);
        end
        // Vector 8: o_opcode_x86_BTS_reg_mem_with_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAB;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b1) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 8 (o_opcode_x86_BTS_reg_mem_with_reg)");
            $finish(1);
        end
        // Vector 9: o_opcode_x86_CDQ_convert_double_word_to_quad_word
        i_instruction[0] = 8'h99;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b1) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 9 (o_opcode_x86_CDQ_convert_double_word_to_quad_word)");
            $finish(1);
        end
        // Vector 10: o_opcode_x86_CWDE_convert_word_to_double
        i_instruction[0] = 8'h98;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b1) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 10 (o_opcode_x86_CWDE_convert_word_to_double)");
            $finish(1);
        end
        // Vector 11: o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h80;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b1) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 11 (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp)");
            $finish(1);
        end
        // Vector 12: o_opcode_x86_LFS_load_pointer_to_FS
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB4;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b1) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 12 (o_opcode_x86_LFS_load_pointer_to_FS)");
            $finish(1);
        end
        // Vector 13: o_opcode_x86_LGS_load_pointer_to_GS
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b1) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 13 (o_opcode_x86_LGS_load_pointer_to_GS)");
            $finish(1);
        end
        // Vector 14: o_opcode_x86_LSS_load_pointer_to_SS
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b1) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 14 (o_opcode_x86_LSS_load_pointer_to_SS)");
            $finish(1);
        end
        // Vector 15: o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hBE;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b1) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 15 (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg)");
            $finish(1);
        end
        // Vector 16: o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB6;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b1) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 16 (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg)");
            $finish(1);
        end
        // Vector 17: o_opcode_x86_MOV_CR_from_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h22;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b1) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 17 (o_opcode_x86_MOV_CR_from_reg)");
            $finish(1);
        end
        // Vector 18: o_opcode_x86_MOV_reg_from_CR
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h20;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b1) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 18 (o_opcode_x86_MOV_reg_from_CR)");
            $finish(1);
        end
        // Vector 19: o_opcode_x86_MOV_DR_from_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h23;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b1) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 19 (o_opcode_x86_MOV_DR_from_reg)");
            $finish(1);
        end
        // Vector 20: o_opcode_x86_MOV_reg_from_DR
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h21;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b1) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 20 (o_opcode_x86_MOV_reg_from_DR)");
            $finish(1);
        end
        // Vector 21: o_opcode_x86_MOV_TR_from_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h26;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b1) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 21 (o_opcode_x86_MOV_TR_from_reg)");
            $finish(1);
        end
        // Vector 22: o_opcode_x86_MOV_reg_from_TR
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h24;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b1) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 22 (o_opcode_x86_MOV_reg_from_TR)");
            $finish(1);
        end
        // Vector 23: o_opcode_x86_SHLD_reg_mem_by_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hA4;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b1) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 23 (o_opcode_x86_SHLD_reg_mem_by_imm)");
            $finish(1);
        end
        // Vector 24: o_opcode_x86_SHLD_reg_mem_by_CL
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hA5;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b1) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 24 (o_opcode_x86_SHLD_reg_mem_by_CL)");
            $finish(1);
        end
        // Vector 25: o_opcode_x86_SHRD_reg_mem_by_imm
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAC;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b1) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 25 (o_opcode_x86_SHRD_reg_mem_by_imm)");
            $finish(1);
        end
        // Vector 26: o_opcode_x86_SHRD_reg_mem_by_CL
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAD;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b1) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 26 (o_opcode_x86_SHRD_reg_mem_by_CL)");
            $finish(1);
        end
        // Vector 27: o_opcode_x86_IMUL_reg_with_reg_mem
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAF;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSF_bit_scan_forward !== 1'b0) ||
            (o_opcode_x86_BSR_bit_scan_reverse !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BT_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTC_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTR_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_imm !== 1'b0) ||
            (o_opcode_x86_BTS_reg_mem_with_reg !== 1'b0) ||
            (o_opcode_x86_CDQ_convert_double_word_to_quad_word !== 1'b0) ||
            (o_opcode_x86_CWDE_convert_word_to_double !== 1'b0) ||
            (o_opcode_x86_Jcc_jump_if_cond_is_met_full_disp !== 1'b0) ||
            (o_opcode_x86_LFS_load_pointer_to_FS !== 1'b0) ||
            (o_opcode_x86_LGS_load_pointer_to_GS !== 1'b0) ||
            (o_opcode_x86_LSS_load_pointer_to_SS !== 1'b0) ||
            (o_opcode_x86_MOVSX_move_with_sign_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVZX_move_with_zero_extend_mem_reg_to_reg !== 1'b0) ||
            (o_opcode_x86_MOV_CR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_CR !== 1'b0) ||
            (o_opcode_x86_MOV_DR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_DR !== 1'b0) ||
            (o_opcode_x86_MOV_TR_from_reg !== 1'b0) ||
            (o_opcode_x86_MOV_reg_from_TR !== 1'b0) ||
            (o_opcode_x86_POP_sreg_3 !== 1'b0) ||
            (o_opcode_x86_PUSH_sreg_3 !== 1'b0) ||
            (o_opcode_x86_SETcc_byte_set_on_condition !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHLD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_imm !== 1'b0) ||
            (o_opcode_x86_SHRD_reg_mem_by_CL !== 1'b0) ||
            (o_opcode_x86_IMUL_reg_with_reg_mem !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_386 vector 27 (o_opcode_x86_IMUL_reg_with_reg_mem)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_386_tb");
        $finish;
    end

endmodule
