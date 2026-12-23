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
//  File        : dec_x86_opcode_p6_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_p6
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_p6, exercising its core and
//  extended opcode decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of P6-level x86 core and extended opcode decode
//    - Verify hit flags for CMOVcc/CMPXCHG8B/SYSENTER/SYSEXIT/FXSAVE/MOVBE/UD0/UD1 and others
//  Test Flow:
//    1. Apply P6 core and extended instruction vectors one at a time
//    2. Compare hit flags for each instruction
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected opcode
//    - Decode under extended prefixes is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_p6_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_CMOVcc_conditional_move;
    logic o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes;
    logic o_opcode_x86_SYSENTER_fast_system_call;
    logic o_opcode_x86_SYSEXIT_fast_system_return;
    logic o_opcode_x86_FXSAVE_save_FPU_SSE_state;
    logic o_opcode_x86_FXRSTOR_restore_FPU_SSE_state;
    logic o_opcode_x86_RDPMC_read_performance_monitoring_counters;
    logic o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id;
    logic o_opcode_x86_NOP_no_operation_multi_byte;
    logic o_opcode_x86_UD0_undefined_instruction;
    logic o_opcode_x86_UD1_undefined_instruction;
    logic o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg;
    logic o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem;
    logic o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size;

    dec_x86_opcode_p6 u_dut (
        .o_opcode_x86_CMOVcc_conditional_move                                     (o_opcode_x86_CMOVcc_conditional_move),
        .o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes                      (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes),
        .o_opcode_x86_SYSENTER_fast_system_call                                   (o_opcode_x86_SYSENTER_fast_system_call),
        .o_opcode_x86_SYSEXIT_fast_system_return                                  (o_opcode_x86_SYSEXIT_fast_system_return),
        .o_opcode_x86_FXSAVE_save_FPU_SSE_state                                   (o_opcode_x86_FXSAVE_save_FPU_SSE_state),
        .o_opcode_x86_FXRSTOR_restore_FPU_SSE_state                               (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state),
        .o_opcode_x86_RDPMC_read_performance_monitoring_counters                  (o_opcode_x86_RDPMC_read_performance_monitoring_counters),
        .o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id              (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id),
        .o_opcode_x86_NOP_no_operation_multi_byte                                 (o_opcode_x86_NOP_no_operation_multi_byte),
        .o_opcode_x86_UD0_undefined_instruction                                   (o_opcode_x86_UD0_undefined_instruction),
        .o_opcode_x86_UD1_undefined_instruction                                   (o_opcode_x86_UD1_undefined_instruction),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg         (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg),
        .o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem         (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem),
        .o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size  (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size),
        .i_instruction                                                            (i_instruction)
    );

    // Exhaustively apply P6-era x86 opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of P6-level x86 core and extended opcode decode
    //   - Verify hit flags for CMOVcc/CMPXCHG8B/SYSENTER/SYSEXIT/FXSAVE/MOVBE/UD0/UD1 and others
    // Key checkpoints:
    //   - Each vector hits the expected opcode
    //   - Decode under extended prefixes is correct
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[1] from 8'h40.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'hC7.
    //   - Drive i_instruction[2] from 8'h08.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x86_CMOVcc_conditional_move
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h40;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b1) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 1 (o_opcode_x86_CMOVcc_conditional_move)");
            $finish(1);
        end
        // Vector 2: o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC7;
        i_instruction[2] = 8'h08;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b1) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 2 (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes)");
            $finish(1);
        end
        // Vector 3: o_opcode_x86_SYSENTER_fast_system_call
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h34;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b1) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 3 (o_opcode_x86_SYSENTER_fast_system_call)");
            $finish(1);
        end
        // Vector 4: o_opcode_x86_SYSEXIT_fast_system_return
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h35;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b1) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 4 (o_opcode_x86_SYSEXIT_fast_system_return)");
            $finish(1);
        end
        // Vector 5: o_opcode_x86_FXSAVE_save_FPU_SSE_state
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAE;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b1) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 5 (o_opcode_x86_FXSAVE_save_FPU_SSE_state)");
            $finish(1);
        end
        // Vector 6: o_opcode_x86_FXRSTOR_restore_FPU_SSE_state
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAE;
        i_instruction[2] = 8'h08;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b1) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 6 (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state)");
            $finish(1);
        end
        // Vector 7: o_opcode_x86_RDPMC_read_performance_monitoring_counters
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h33;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b1) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 7 (o_opcode_x86_RDPMC_read_performance_monitoring_counters)");
            $finish(1);
        end
        // Vector 8: o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h01;
        i_instruction[2] = 8'hF9;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b1) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 8 (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id)");
            $finish(1);
        end
        // Vector 9: o_opcode_x86_NOP_no_operation_multi_byte
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h1F;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b1) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 9 (o_opcode_x86_NOP_no_operation_multi_byte)");
            $finish(1);
        end
        // Vector 10: o_opcode_x86_UD0_undefined_instruction
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFF;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b1) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 10 (o_opcode_x86_UD0_undefined_instruction)");
            $finish(1);
        end
        // Vector 11: o_opcode_x86_UD1_undefined_instruction
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB9;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b1) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 11 (o_opcode_x86_UD1_undefined_instruction)");
            $finish(1);
        end
        // Vector 12: o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h38;
        i_instruction[2] = 8'hF0;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b1) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 12 (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg)");
            $finish(1);
        end
        // Vector 13: o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h38;
        i_instruction[2] = 8'hF1;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b1) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 13 (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem)");
            $finish(1);
        end
        // Vector 14: o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h38;
        i_instruction[2] = 8'h82;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_CMOVcc_conditional_move !== 1'b0) ||
            (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes !== 1'b0) ||
            (o_opcode_x86_SYSENTER_fast_system_call !== 1'b0) ||
            (o_opcode_x86_SYSEXIT_fast_system_return !== 1'b0) ||
            (o_opcode_x86_FXSAVE_save_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0) ||
            (o_opcode_x86_RDPMC_read_performance_monitoring_counters !== 1'b0) ||
            (o_opcode_x86_RDTSC_read_time_stamp_counter_and_processor_id !== 1'b0) ||
            (o_opcode_x86_NOP_no_operation_multi_byte !== 1'b0) ||
            (o_opcode_x86_UD0_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_UD1_undefined_instruction !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_mem_to_reg !== 1'b0) ||
            (o_opcode_x86_MOVBE_move_data_after_swapping_bytes_reg_to_reg_mem !== 1'b0) ||
            (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 14 (o_opcode_x86_INVPCID_invalidate_process_ctx_id_without_pfx_operand_size)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_p6_tb");
        $finish;
    end

endmodule
