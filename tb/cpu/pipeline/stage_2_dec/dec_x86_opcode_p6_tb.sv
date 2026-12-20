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
//  Directed decode testbench for dec_x86_opcode_p6, exercising its opcode and
//  operand decode cases.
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

    dec_x86_opcode_p6 u_dut (
        .o_opcode_x86_CMOVcc_conditional_move                (o_opcode_x86_CMOVcc_conditional_move),
        .o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes (o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes),
        .o_opcode_x86_SYSENTER_fast_system_call              (o_opcode_x86_SYSENTER_fast_system_call),
        .o_opcode_x86_SYSEXIT_fast_system_return             (o_opcode_x86_SYSEXIT_fast_system_return),
        .o_opcode_x86_FXSAVE_save_FPU_SSE_state              (o_opcode_x86_FXSAVE_save_FPU_SSE_state),
        .o_opcode_x86_FXRSTOR_restore_FPU_SSE_state          (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state),
        .i_instruction                                       (i_instruction)
    );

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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0)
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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0)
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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0)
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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0)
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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b0)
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
            (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_p6 vector 6 (o_opcode_x86_FXRSTOR_restore_FPU_SSE_state)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_p6_tb");
        $finish;
    end

endmodule
