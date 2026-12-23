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
//  File        : dec_x86_opcode_p5_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_p5
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_p5, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of Pentium-level x86 opcode decode
//    - Verify hit flags for RDTSC/RDMSR/WRMSR/RSM
//  Test Flow:
//    1. Apply P5 instruction vectors one at a time
//    2. Compare hit flags for each instruction
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected opcode
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_p5_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_RDTSC_read_time_stamp_counter;
    logic o_opcode_x86_RDMSR_read_from_model_specific_reg;
    logic o_opcode_x86_WRMSR_write_to_model_specific_register;
    logic o_opcode_x86_RSM_resume_from_system_management_mode;

    dec_x86_opcode_p5 u_dut (
        .o_opcode_x86_RDTSC_read_time_stamp_counter          (o_opcode_x86_RDTSC_read_time_stamp_counter),
        .o_opcode_x86_RDMSR_read_from_model_specific_reg     (o_opcode_x86_RDMSR_read_from_model_specific_reg),
        .o_opcode_x86_WRMSR_write_to_model_specific_register (o_opcode_x86_WRMSR_write_to_model_specific_register),
        .o_opcode_x86_RSM_resume_from_system_management_mode (o_opcode_x86_RSM_resume_from_system_management_mode),
        .i_instruction                                       (i_instruction)
    );

    // Exhaustively apply P5-era x86 opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of Pentium-level x86 opcode decode
    //   - Verify hit flags for RDTSC/RDMSR/WRMSR/RSM
    // Key checkpoints:
    //   - Each vector hits the expected opcode
    //   - The test ends with PASS
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[1] from 8'h31.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h32.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'h30.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x86_RDTSC_read_time_stamp_counter
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h31;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_RDTSC_read_time_stamp_counter !== 1'b1) ||
            (o_opcode_x86_RDMSR_read_from_model_specific_reg !== 1'b0) ||
            (o_opcode_x86_WRMSR_write_to_model_specific_register !== 1'b0) ||
            (o_opcode_x86_RSM_resume_from_system_management_mode !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p5 vector 1 (o_opcode_x86_RDTSC_read_time_stamp_counter)");
            $finish(1);
        end
        // Vector 2: o_opcode_x86_RDMSR_read_from_model_specific_reg
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h32;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_RDTSC_read_time_stamp_counter !== 1'b0) ||
            (o_opcode_x86_RDMSR_read_from_model_specific_reg !== 1'b1) ||
            (o_opcode_x86_WRMSR_write_to_model_specific_register !== 1'b0) ||
            (o_opcode_x86_RSM_resume_from_system_management_mode !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p5 vector 2 (o_opcode_x86_RDMSR_read_from_model_specific_reg)");
            $finish(1);
        end
        // Vector 3: o_opcode_x86_WRMSR_write_to_model_specific_register
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h30;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_RDTSC_read_time_stamp_counter !== 1'b0) ||
            (o_opcode_x86_RDMSR_read_from_model_specific_reg !== 1'b0) ||
            (o_opcode_x86_WRMSR_write_to_model_specific_register !== 1'b1) ||
            (o_opcode_x86_RSM_resume_from_system_management_mode !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_p5 vector 3 (o_opcode_x86_WRMSR_write_to_model_specific_register)");
            $finish(1);
        end
        // Vector 4: o_opcode_x86_RSM_resume_from_system_management_mode
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hAA;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_RDTSC_read_time_stamp_counter !== 1'b0) ||
            (o_opcode_x86_RDMSR_read_from_model_specific_reg !== 1'b0) ||
            (o_opcode_x86_WRMSR_write_to_model_specific_register !== 1'b0) ||
            (o_opcode_x86_RSM_resume_from_system_management_mode !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_p5 vector 4 (o_opcode_x86_RSM_resume_from_system_management_mode)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_p5_tb");
        $finish;
    end

endmodule
