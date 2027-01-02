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
//  File       : dec_x86_opcode_286.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction-class decode table for the 80286 protected-mode instruction
//  extensions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_ARPL, o_opcode_x86_CLTS,
//  o_opcode_x86_LGDT, o_opcode_x86_SGDT, o_opcode_x86_LIDT, o_opcode_x86_SIDT,
//  o_opcode_x86_LLDT, among others.
//
//  Continuous assignments include o_opcode_x86_LGDT = is_0f01_opcode &
//  instr_b2_bits_5_3_eq_2; o_opcode_x86_SGDT = is_0f01_opcode &
//  instr_b2_bits_5_3_eq_0; o_opcode_x86_LIDT = is_0f01_opcode &
//  instr_b2_bits_5_3_eq_3; o_opcode_x86_SIDT = is_0f01_opcode &
//  instr_b2_bits_5_3_eq_1; o_opcode_x86_LLDT = is_0f00_opcode &
//  instr_b2_bits_5_3_eq_2.
// ============================================================================

module dec_x86_opcode_286 (
    output logic              o_opcode_x86_ARPL,  // adjust_RPL_field_of_selector
    output logic              o_opcode_x86_CLTS,  // clear_task_switched_flag
    output logic              o_opcode_x86_LGDT,  // load_global_descriptor_table_reg
    output logic              o_opcode_x86_SGDT,  // store_global_descriptor_table_register
    output logic              o_opcode_x86_LIDT,  // load_interrupt_descriptor_table_reg
    output logic              o_opcode_x86_SIDT,  // store_interrupt_descriptor_table_register
    output logic              o_opcode_x86_LLDT,  // load_local_descriptor_table_reg
    output logic              o_opcode_x86_SLDT,  // store_local_descriptor_table_register
    output logic              o_opcode_x86_LMSW,  // load_status_word
    output logic              o_opcode_x86_SMSW,  // store_machine_status_word
    output logic              o_opcode_x86_LTR,   // load_task_register
    output logic              o_opcode_x86_STR,   // store_task_register
    output logic              o_opcode_x86_LAR,   // load_access_rights_byte
    output logic              o_opcode_x86_LSL,   // load_segment_limit
    output logic              o_opcode_x86_VERR,  // verify_a_segment_for_reading
    output logic              o_opcode_x86_VERW,  // verify_a_segment_for_writing
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // 80286 new instructions

    // Instruction field comparisons.
    wire logic instr_b1_eq_00         = (i_instruction[1][ 7: 0] == 8'b0000_0000);
    wire logic instr_b1_eq_01         = (i_instruction[1][ 7: 0] == 8'b0000_0001);
    wire logic instr_b1_eq_02         = (i_instruction[1][ 7: 0] == 8'b0000_0010);
    wire logic instr_b1_eq_03         = (i_instruction[1][ 7: 0] == 8'b0000_0011);
    wire logic instr_b1_eq_06         = (i_instruction[1][ 7: 0] == 8'b0000_0110);
    wire logic instr_b2_bits_5_3_eq_0 = (i_instruction[2][ 5: 3] == 3'b000);
    wire logic instr_b2_bits_5_3_eq_1 = (i_instruction[2][ 5: 3] == 3'b001);
    wire logic instr_b2_bits_5_3_eq_2 = (i_instruction[2][ 5: 3] == 3'b010);
    wire logic instr_b2_bits_5_3_eq_3 = (i_instruction[2][ 5: 3] == 3'b011);
    wire logic instr_b2_bits_5_3_eq_4 = (i_instruction[2][ 5: 3] == 3'b100);
    wire logic instr_b2_bits_5_3_eq_5 = (i_instruction[2][ 5: 3] == 3'b101);
    wire logic instr_b2_bits_5_3_eq_6 = (i_instruction[2][ 5: 3] == 3'b110);

    // Shared two-byte escape / 0F 00, 0F 01 opcode-group predicates.
    wire logic is_0f_opcode   = (i_instruction[0][ 7: 0] == 8'b0000_1111);
    wire logic is_0f00_opcode = is_0f_opcode & instr_b1_eq_00;
    wire logic is_0f01_opcode = is_0f_opcode & instr_b1_eq_01;

    // ============================================================
    // Descriptor tables
    // ============================================================
    assign o_opcode_x86_LGDT = is_0f01_opcode & instr_b2_bits_5_3_eq_2; // load_global_descriptor_table_reg
    assign o_opcode_x86_SGDT = is_0f01_opcode & instr_b2_bits_5_3_eq_0; // store_global_descriptor_table_register
    assign o_opcode_x86_LIDT = is_0f01_opcode & instr_b2_bits_5_3_eq_3; // load_interrupt_descriptor_table_reg
    assign o_opcode_x86_SIDT = is_0f01_opcode & instr_b2_bits_5_3_eq_1; // store_interrupt_descriptor_table_register
    assign o_opcode_x86_LLDT = is_0f00_opcode & instr_b2_bits_5_3_eq_2; // load_local_descriptor_table_reg
    assign o_opcode_x86_SLDT = is_0f00_opcode & instr_b2_bits_5_3_eq_0; // store_local_descriptor_table_register

    // ============================================================
    // Protection and task registers
    // ============================================================
    assign o_opcode_x86_ARPL = (i_instruction[0][7: 0] == 8'b0110_0011); // adjust_RPL_field_of_selector
    assign o_opcode_x86_CLTS = is_0f_opcode & instr_b1_eq_06; // clear_task_switched_flag
    assign o_opcode_x86_LMSW = is_0f01_opcode & instr_b2_bits_5_3_eq_6; // load_status_word
    assign o_opcode_x86_SMSW = is_0f01_opcode & instr_b2_bits_5_3_eq_4; // store_machine_status_word
    assign o_opcode_x86_LTR  = is_0f00_opcode & instr_b2_bits_5_3_eq_3; // load_task_register
    assign o_opcode_x86_STR  = is_0f00_opcode & instr_b2_bits_5_3_eq_1; // store_task_register
    assign o_opcode_x86_LAR  = is_0f_opcode & instr_b1_eq_02; // load_access_rights_byte
    assign o_opcode_x86_LSL  = is_0f_opcode & instr_b1_eq_03; // load_segment_limit
    assign o_opcode_x86_VERR = is_0f00_opcode & instr_b2_bits_5_3_eq_4; // verify_a_segment_for_reading
    assign o_opcode_x86_VERW = is_0f00_opcode & instr_b2_bits_5_3_eq_5; // verify_a_segment_for_writing

endmodule
