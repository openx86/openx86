// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : dec_x86_opcode_p6.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  P6 opcode decoder covering the core P6 instructions and the later P6
//  extensions (extended opcodes, multi-byte NOP, MOVBE and INVPCID).
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_CMOVcc, o_opcode_x86_CMPXCHG8B,
//  o_opcode_x86_SYSENTER, o_opcode_x86_SYSEXIT, o_opcode_x86_FXSAVE,
//  o_opcode_x86_FXRSTOR, o_opcode_x86_RDPMC, among others.
//
//  Continuous assignments include o_opcode_x86_CMOVcc = esc_0f & (op >= 8'h40)
//  & (op <= 8'h4F); o_opcode_x86_MOVBE_reg_mem_to_reg = is_0f38_opcode &
//  instr_b2_eq_f0; o_opcode_x86_MOVBE_reg_to_reg_mem = is_0f38_opcode &
//  instr_b2_eq_f1; o_opcode_x86_NOP_multibyte = esc_0f & (op == 8'h1F) &
//  (modrm_reg == 3'b000); o_opcode_x86_UD0 = esc_0f & (op == 8'hFF).
// ============================================================================

module dec_x86_opcode_p6 (
    output logic              o_opcode_x86_CMOVcc,                // conditional_move
    output logic              o_opcode_x86_CMPXCHG8B,             // compare_and_exchange_8_bytes
    output logic              o_opcode_x86_SYSENTER,              // fast_system_call
    output logic              o_opcode_x86_SYSEXIT,               // fast_system_return
    output logic              o_opcode_x86_FXSAVE,                // save_FPU_MMX_state
    output logic              o_opcode_x86_FXRSTOR,               // restore_FPU_MMX_state
    output logic              o_opcode_x86_RDPMC,                 // read_performance_monitoring_counters
    output logic              o_opcode_x86_RDTSCP,                // read_time_stamp_counter_and_processor_id
    output logic              o_opcode_x86_NOP_multibyte,         // no_operation
    output logic              o_opcode_x86_UD0,                   // undefined_instruction
    output logic              o_opcode_x86_UD1,                   // undefined_instruction
    output logic              o_opcode_x86_MOVBE_reg_mem_to_reg,  // move_data_after_swapping_bytes
    output logic              o_opcode_x86_MOVBE_reg_to_reg_mem,  // move_data_after_swapping_bytes
    output logic              o_opcode_x86_INVPCID,               // invalidate_process_ctx_id_without_pfx_operand_size
    input  logic [3: 0][7: 0] i_instruction
);

    logic [ 7: 0] op;

    // Instruction field comparisons.
    wire logic instr_b2_eq_82         = (i_instruction[2][ 7: 0] == 8'h82);
    wire logic instr_b2_eq_f0         = (i_instruction[2][ 7: 0] == 8'hF0);
    wire logic instr_b2_eq_f1         = (i_instruction[2][ 7: 0] == 8'hF1);
    wire logic instr_b2_eq_f9         = (i_instruction[2][ 7: 0] == 8'hF9);
    wire logic instr_b2_bits_7_6_ne_3 = (i_instruction[2][ 7: 6] != 2'b11);

    wire logic esc_0f                 = (i_instruction[0][7: 0] == 8'h0F);
    assign op                         = i_instruction[1][7: 0];
    wire logic [ 2: 0] modrm_reg      = i_instruction[2][5: 3];
    wire logic         is_0f38_opcode = esc_0f & (op == 8'h38);

    // ============================================================
    // Data transfer and conversion
    // ============================================================
    assign o_opcode_x86_CMOVcc               = esc_0f & (op >= 8'h40) & (op <= 8'h4F); // conditional_move
    assign o_opcode_x86_MOVBE_reg_mem_to_reg = is_0f38_opcode & instr_b2_eq_f0; // move_data_after_swapping_bytes
    assign o_opcode_x86_MOVBE_reg_to_reg_mem = is_0f38_opcode & instr_b2_eq_f1; // move_data_after_swapping_bytes

    // ============================================================
    // Bounds and processor control
    // ============================================================
    assign o_opcode_x86_NOP_multibyte = esc_0f & (op == 8'h1F) & (modrm_reg == 3'b000); // no_operation
    assign o_opcode_x86_UD0           = esc_0f & (op == 8'hFF); // undefined_instruction
    assign o_opcode_x86_UD1           = esc_0f & (op == 8'hB9); // undefined_instruction

    // ============================================================
    // Atomic instructions
    // ============================================================
    assign o_opcode_x86_CMPXCHG8B = esc_0f & (op == 8'hC7) & (modrm_reg == 3'b001); // compare_and_exchange_8_bytes

    // ============================================================
    // Cache and translation control
    // ============================================================
    assign o_opcode_x86_INVPCID = is_0f38_opcode & instr_b2_eq_82; // invalidate_process_ctx_id_without_pfx_operand_size

    // ============================================================
    // Processor identification and counters
    // ============================================================
    assign o_opcode_x86_RDPMC  = esc_0f & (op == 8'h33); // read_performance_monitoring_counters
    assign o_opcode_x86_RDTSCP = esc_0f & (op == 8'h01) & instr_b2_eq_f9; // read_time_stamp_counter_and_processor_id

    // ============================================================
    // System entry and management
    // ============================================================
    assign o_opcode_x86_SYSENTER = esc_0f & (op == 8'h34); // fast_system_call
    assign o_opcode_x86_SYSEXIT  = esc_0f & (op == 8'h35); // fast_system_return

    // ============================================================
    // Floating point state
    // ============================================================
    assign o_opcode_x86_FXSAVE  = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b000) & instr_b2_bits_7_6_ne_3; // save_FPU_MMX_state
    assign o_opcode_x86_FXRSTOR = esc_0f & (op == 8'hAE) & (modrm_reg == 3'b001) & instr_b2_bits_7_6_ne_3; // restore_FPU_MMX_state

endmodule
