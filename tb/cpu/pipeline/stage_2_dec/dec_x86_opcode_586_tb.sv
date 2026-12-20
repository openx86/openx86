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
//  File        : dec_x86_opcode_586_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_586
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_586, exercising its opcode
//  and operand decode cases.
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_586_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_RDTSC_read_time_stamp_counter;
    logic o_opcode_x86_RDMSR_read_from_model_specific_reg;
    logic o_opcode_x86_WRMSR_write_to_model_specific_register;
    logic o_opcode_x86_RSM_resume_from_system_management_mode;

    dec_x86_opcode_586 u_dut (
        .o_opcode_x86_RDTSC_read_time_stamp_counter          (o_opcode_x86_RDTSC_read_time_stamp_counter),
        .o_opcode_x86_RDMSR_read_from_model_specific_reg     (o_opcode_x86_RDMSR_read_from_model_specific_reg),
        .o_opcode_x86_WRMSR_write_to_model_specific_register (o_opcode_x86_WRMSR_write_to_model_specific_register),
        .o_opcode_x86_RSM_resume_from_system_management_mode (o_opcode_x86_RSM_resume_from_system_management_mode),
        .i_instruction                                       (i_instruction)
    );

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
            $display("FAIL dec_x86_opcode_586 vector 1 (o_opcode_x86_RDTSC_read_time_stamp_counter)");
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
            $display("FAIL dec_x86_opcode_586 vector 2 (o_opcode_x86_RDMSR_read_from_model_specific_reg)");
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
            $display("FAIL dec_x86_opcode_586 vector 3 (o_opcode_x86_WRMSR_write_to_model_specific_register)");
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
            $display("FAIL dec_x86_opcode_586 vector 4 (o_opcode_x86_RSM_resume_from_system_management_mode)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_586_tb");
        $finish;
    end

endmodule
