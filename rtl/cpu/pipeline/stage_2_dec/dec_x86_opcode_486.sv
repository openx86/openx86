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
//  File        : dec_x86_opcode_486.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x86_opcode_486 module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Instruction-class decode table for the 80486 instruction extensions.
// ============================================================================

module dec_x86_opcode_486 (
    output logic                o_opcode_x86_BSWAP,   // byte_swap
    output logic                o_opcode_x86_CMPXCHG, // compare_and_exchange
    output logic                o_opcode_x86_CPUID,   // CPU_identification
    output logic                o_opcode_x86_INVD,    // invalidate_cache
    output logic                o_opcode_x86_INVLPG,  // invalidate_TLB_entry
    output logic                o_opcode_x86_WBINVD,  // writeback_and_invalidate_data_cache
    output logic                o_opcode_x86_XADD,    // exchange_and_add
    output logic                o_opcode_x86_UD2,     // undefined_instruction
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    // 80486 new instructions

    // Shared two-byte escape predicate.
    logic is_0f_opcode;
    assign is_0f_opcode = (i_instruction[0][ 7: 0] == 8'b0000_1111);

    assign o_opcode_x86_BSWAP = (is_0f_opcode) & (i_instruction[1][7: 3] == 5'b1100_1); // byte_swap

    assign o_opcode_x86_CMPXCHG = (is_0f_opcode) & (i_instruction[1][7: 1] == 7'b1011_000); // compare_and_exchange

    assign o_opcode_x86_CPUID = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b1010_0010); // CPU_identification

    assign o_opcode_x86_INVD = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0000_1000); // invalidate_cache

    assign o_opcode_x86_INVLPG = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0000_0001) & (i_instruction[2][7: 6] != 2'b11) & (i_instruction[2][5: 3] == 3'b111); // invalidate_TLB_entry

    assign o_opcode_x86_WBINVD = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0000_1001); // writeback_and_invalidate_data_cache

    assign o_opcode_x86_XADD = (is_0f_opcode) & (i_instruction[1][7: 1] == 7'b1100_000); // exchange_and_add

    assign o_opcode_x86_UD2 = (is_0f_opcode) & (i_instruction[1][7: 0] == 8'b0000_1011); // undefined_instruction

endmodule
