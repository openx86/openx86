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
//  File        : dec_x86_opcode_p5.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x86_opcode_p5 module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Instruction-class decode table for the Pentium (P5) instruction
//  extensions.
// ============================================================================

module dec_x86_opcode_p5 (
    output logic                o_opcode_x86_RDTSC, // read_time_stamp_counter
    output logic                o_opcode_x86_RDMSR, // read_from_model_specific_reg
    output logic                o_opcode_x86_WRMSR, // write_to_model_specific_register
    output logic                o_opcode_x86_RSM,   // resume_from_system_management_mode
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    // Pentium (P5) new instructions

    // Shared two-byte escape predicate.
    logic is_0f_opcode;
    assign is_0f_opcode = (i_instruction[0][ 7: 0] == 8'b0000_1111);

    assign o_opcode_x86_RDTSC = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0011_0001); // read_time_stamp_counter

    assign o_opcode_x86_RDMSR = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0011_0010); // read_from_model_specific_reg

    assign o_opcode_x86_WRMSR = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0011_0000); // write_to_model_specific_register

    assign o_opcode_x86_RSM = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b1010_1010); // resume_from_system_management_mode

endmodule
