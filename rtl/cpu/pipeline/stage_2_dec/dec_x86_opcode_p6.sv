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
//  P6 opcode decoder covering the core P6 instructions and the later P6
//  extensions (extended opcodes, multi-byte NOP, MOVBE and INVPCID).
// ============================================================================

module dec_x86_opcode_p6 (
    output logic                o_opcode_x86_CMOVcc,               // conditional_move
    output logic                o_opcode_x86_CMPXCHG8B,            // compare_and_exchange_8_bytes
    output logic                o_opcode_x86_SYSENTER,             // fast_system_call
    output logic                o_opcode_x86_SYSEXIT,              // fast_system_return
    output logic                o_opcode_x86_FXSAVE,               // save_FPU_MMX_state
    output logic                o_opcode_x86_FXRSTOR,              // restore_FPU_MMX_state
    output logic                o_opcode_x86_RDPMC,                // read_performance_monitoring_counters
    output logic                o_opcode_x86_RDTSCP,               // read_time_stamp_counter_and_processor_id
    output logic                o_opcode_x86_NOP_multibyte,        // no_operation
    output logic                o_opcode_x86_UD0,                  // undefined_instruction
    output logic                o_opcode_x86_UD1,                  // undefined_instruction
    output logic                o_opcode_x86_MOVBE_reg_mem_to_reg, // move_data_after_swapping_bytes
    output logic                o_opcode_x86_MOVBE_reg_to_reg_mem, // move_data_after_swapping_bytes
    output logic                o_opcode_x86_INVPCID,              // invalidate_process_ctx_id_without_pfx_operand_size
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    logic         esc_0f;
    logic         is_0f38_opcode;
    logic [ 7: 0] op;
    logic [ 2: 0] modrm_reg;

    assign esc_0f         = (i_instruction[0][7: 0] == 8'h0F);
    assign op             = i_instruction[1][7: 0];
    assign modrm_reg      = i_instruction[2][5: 3];
    assign is_0f38_opcode = esc_0f & (op == 8'h38);

    // ============================================================
    // P6 conditional and atomic instructions
    // ============================================================
    assign o_opcode_x86_CMOVcc    = esc_0f & (op >= 8'h40) & (op <= 8'h4F); // conditional_move
    assign o_opcode_x86_CMPXCHG8B = esc_0f & (op == 8'hC7) & (modrm_reg == 3'b001); // compare_and_exchange_8_bytes

    // ============================================================
    // P6 fast call / return
    // ============================================================
    assign o_opcode_x86_SYSENTER = esc_0f & (op == 8'h34); // fast_system_call
    assign o_opcode_x86_SYSEXIT  = esc_0f & (op == 8'h35); // fast_system_return

    // ============================================================
    // P6 FXSAVE / FXRSTOR
    // ============================================================
    assign o_opcode_x86_FXSAVE  = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b000) & (i_instruction[2][7: 6] != 2'b11); // save_FPU_MMX_state
    assign o_opcode_x86_FXRSTOR = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b001) & (i_instruction[2][7: 6] != 2'b11); // restore_FPU_MMX_state

    // ============================================================
    // P6 extension opcodes (two-byte escape and 0F 38 group)
    // ============================================================
    assign o_opcode_x86_RDPMC = esc_0f & (op == 8'h33); // read_performance_monitoring_counters

    assign o_opcode_x86_RDTSCP = esc_0f & (op == 8'h01) & (i_instruction[2][7: 0] == 8'hF9); // read_time_stamp_counter_and_processor_id

    assign o_opcode_x86_NOP_multibyte = esc_0f & (op == 8'h1F) & (modrm_reg == 3'b000); // no_operation

    assign o_opcode_x86_UD0 = esc_0f & (op == 8'hFF); // undefined_instruction

    assign o_opcode_x86_UD1 = esc_0f & (op == 8'hB9); // undefined_instruction

    assign o_opcode_x86_MOVBE_reg_mem_to_reg = is_0f38_opcode & (i_instruction[2][7: 0] == 8'hF0); // move_data_after_swapping_bytes
    assign o_opcode_x86_MOVBE_reg_to_reg_mem = is_0f38_opcode & (i_instruction[2][7: 0] == 8'hF1); // move_data_after_swapping_bytes

    assign o_opcode_x86_INVPCID = is_0f38_opcode & (i_instruction[2][7: 0] == 8'h82); // invalidate_process_ctx_id_without_pfx_operand_size

endmodule
