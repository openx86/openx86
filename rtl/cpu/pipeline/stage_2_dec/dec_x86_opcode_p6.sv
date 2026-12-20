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
//  File        : dec_x86_opcode_p6.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Pentium Pro / Pentium II (P6) opcode decode
// ----------------------------------------------------------------------------
//  Module Overview:
//  Pentium Pro / Pentium II (P6) opcode decoder covering the extended
//  instruction set.
// ============================================================================

module dec_x86_opcode_p6 (
    output logic                o_opcode_x86_CMOVcc_conditional_move,
    output logic                o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes,
    output logic                o_opcode_x86_SYSENTER_fast_system_call,
    output logic                o_opcode_x86_SYSEXIT_fast_system_return,
    output logic                o_opcode_x86_FXSAVE_save_FPU_SSE_state,
    output logic                o_opcode_x86_FXRSTOR_restore_FPU_SSE_state,
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    logic         esc_0f;
    logic [ 7: 0] op;
    logic [ 2: 0] modrm_reg;

    assign esc_0f    = (i_instruction[0][7: 0] == 8'h0F);
    assign op        = i_instruction[1][7: 0];
    assign modrm_reg = i_instruction[2][5: 3];

    // ============================================================
    // P6 conditional and atomic instructions
    // ============================================================
    assign o_opcode_x86_CMOVcc_conditional_move                = esc_0f & (op >= 8'h40) & (op <= 8'h4F);
    assign o_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes = esc_0f & (op == 8'hC7) & (modrm_reg == 3'b001);

    // ============================================================
    // P6 fast call / return
    // ============================================================
    assign o_opcode_x86_SYSENTER_fast_system_call  = esc_0f & (op == 8'h34);
    assign o_opcode_x86_SYSEXIT_fast_system_return = esc_0f & (op == 8'h35);

    // ============================================================
    // P6 FXSAVE / FXRSTOR
    // ============================================================
    assign o_opcode_x86_FXSAVE_save_FPU_SSE_state     = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b000);
    assign o_opcode_x86_FXRSTOR_restore_FPU_SSE_state = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b001);

endmodule
