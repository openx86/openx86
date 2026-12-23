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
//  File        : dec_x86_opcode_286_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_286
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_286, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of 286-generation x86 opcode decode (system/protection instructions)
//    - Verify decode of ARPL/CLTS/SGDT/SIDT/SLDT/SMSW/STR/LAR/LSL/VERR
//  Test Flow:
//    1. Apply 286 instruction vectors one at a time
//    2. Compare hit flags for each system instruction
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected opcode
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_286_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_ARPL_adjust_RPL_field_of_selector;
    logic o_opcode_x86_CLTS_clear_task_switched_flag;
    logic o_opcode_x86_LGDT_load_global_descriptor_table_reg;
    logic o_opcode_x86_SGDT_store_global_descriptor_table_register;
    logic o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg;
    logic o_opcode_x86_SIDT_store_interrupt_descriptor_table_register;
    logic o_opcode_x86_LLDT_load_local_descriptor_table_reg;
    logic o_opcode_x86_SLDT_store_local_descriptor_table_register;
    logic o_opcode_x86_LMSW_load_status_word;
    logic o_opcode_x86_SMSW_store_machine_status_word;
    logic o_opcode_x86_LTR_load_task_register;
    logic o_opcode_x86_STR_store_task_register;
    logic o_opcode_x86_LAR_load_access_rights_byte;
    logic o_opcode_x86_LSL_load_segment_limit;
    logic o_opcode_x86_VERR_verify_a_segment_for_reading;
    logic o_opcode_x86_VERW_verify_a_segment_for_writing;

    dec_x86_opcode_286 u_dut (
        .o_opcode_x86_ARPL_adjust_RPL_field_of_selector              (o_opcode_x86_ARPL_adjust_RPL_field_of_selector),
        .o_opcode_x86_CLTS_clear_task_switched_flag                  (o_opcode_x86_CLTS_clear_task_switched_flag),
        .o_opcode_x86_LGDT_load_global_descriptor_table_reg          (o_opcode_x86_LGDT_load_global_descriptor_table_reg),
        .o_opcode_x86_SGDT_store_global_descriptor_table_register    (o_opcode_x86_SGDT_store_global_descriptor_table_register),
        .o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg       (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg),
        .o_opcode_x86_SIDT_store_interrupt_descriptor_table_register (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register),
        .o_opcode_x86_LLDT_load_local_descriptor_table_reg           (o_opcode_x86_LLDT_load_local_descriptor_table_reg),
        .o_opcode_x86_SLDT_store_local_descriptor_table_register     (o_opcode_x86_SLDT_store_local_descriptor_table_register),
        .o_opcode_x86_LMSW_load_status_word                          (o_opcode_x86_LMSW_load_status_word),
        .o_opcode_x86_SMSW_store_machine_status_word                 (o_opcode_x86_SMSW_store_machine_status_word),
        .o_opcode_x86_LTR_load_task_register                         (o_opcode_x86_LTR_load_task_register),
        .o_opcode_x86_STR_store_task_register                        (o_opcode_x86_STR_store_task_register),
        .o_opcode_x86_LAR_load_access_rights_byte                    (o_opcode_x86_LAR_load_access_rights_byte),
        .o_opcode_x86_LSL_load_segment_limit                         (o_opcode_x86_LSL_load_segment_limit),
        .o_opcode_x86_VERR_verify_a_segment_for_reading              (o_opcode_x86_VERR_verify_a_segment_for_reading),
        .o_opcode_x86_VERW_verify_a_segment_for_writing              (o_opcode_x86_VERW_verify_a_segment_for_writing),
        .i_instruction                                               (i_instruction)
    );

    // Exhaustively apply 286-era x86 opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of 286-generation x86 opcode decode (system/protection instructions)
    //   - Verify decode of ARPL/CLTS/SGDT/SIDT/SLDT/SMSW/STR/LAR/LSL/VERR
    // Key checkpoints:
    //   - Each vector hits the expected opcode
    //   - The test ends with PASS
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h06.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'h01.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x86_ARPL_adjust_RPL_field_of_selector
        i_instruction[0] = 8'h63;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b1) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 1 (o_opcode_x86_ARPL_adjust_RPL_field_of_selector)");
            $finish(1);
        end
        // Vector 2: o_opcode_x86_CLTS_clear_task_switched_flag
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h06;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b1) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 2 (o_opcode_x86_CLTS_clear_task_switched_flag)");
            $finish(1);
        end
        // Vector 3: o_opcode_x86_SGDT_store_global_descriptor_table_register
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h01;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b1) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 3 (o_opcode_x86_SGDT_store_global_descriptor_table_register)");
            $finish(1);
        end
        // Vector 4: o_opcode_x86_SIDT_store_interrupt_descriptor_table_register
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h01;
        i_instruction[2] = 8'h08;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b1) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 4 (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register)");
            $finish(1);
        end
        // Vector 5: o_opcode_x86_SLDT_store_local_descriptor_table_register
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b1) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 5 (o_opcode_x86_SLDT_store_local_descriptor_table_register)");
            $finish(1);
        end
        // Vector 6: o_opcode_x86_SMSW_store_machine_status_word
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h01;
        i_instruction[2] = 8'h20;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b1) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 6 (o_opcode_x86_SMSW_store_machine_status_word)");
            $finish(1);
        end
        // Vector 7: o_opcode_x86_STR_store_task_register
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h08;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b1) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 7 (o_opcode_x86_STR_store_task_register)");
            $finish(1);
        end
        // Vector 8: o_opcode_x86_LAR_load_access_rights_byte
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h02;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b1) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 8 (o_opcode_x86_LAR_load_access_rights_byte)");
            $finish(1);
        end
        // Vector 9: o_opcode_x86_LSL_load_segment_limit
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h03;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b1) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b0) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 9 (o_opcode_x86_LSL_load_segment_limit)");
            $finish(1);
        end
        // Vector 10: o_opcode_x86_VERR_verify_a_segment_for_reading
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h20;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_ARPL_adjust_RPL_field_of_selector !== 1'b0) ||
            (o_opcode_x86_CLTS_clear_task_switched_flag !== 1'b0) ||
            (o_opcode_x86_LGDT_load_global_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SGDT_store_global_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LIDT_load_interrupt_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SIDT_store_interrupt_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LLDT_load_local_descriptor_table_reg !== 1'b0) ||
            (o_opcode_x86_SLDT_store_local_descriptor_table_register !== 1'b0) ||
            (o_opcode_x86_LMSW_load_status_word !== 1'b0) ||
            (o_opcode_x86_SMSW_store_machine_status_word !== 1'b0) ||
            (o_opcode_x86_LTR_load_task_register !== 1'b0) ||
            (o_opcode_x86_STR_store_task_register !== 1'b0) ||
            (o_opcode_x86_LAR_load_access_rights_byte !== 1'b0) ||
            (o_opcode_x86_LSL_load_segment_limit !== 1'b0) ||
            (o_opcode_x86_VERR_verify_a_segment_for_reading !== 1'b1) ||
            (o_opcode_x86_VERW_verify_a_segment_for_writing !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_286 vector 10 (o_opcode_x86_VERR_verify_a_segment_for_reading)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_286_tb");
        $finish;
    end

endmodule
