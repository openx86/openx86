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
//  File       : dec_x86_opcode_p5.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction-class decode table for the Pentium (P5) instruction extensions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x86_RDTSC, o_opcode_x86_RDMSR,
//  o_opcode_x86_WRMSR and o_opcode_x86_RSM.
//
//  Continuous assignments include o_opcode_x86_RDTSC = is_0f_opcode &
//  instr_b1_eq_31; o_opcode_x86_RDMSR = is_0f_opcode & instr_b1_eq_32;
//  o_opcode_x86_WRMSR = is_0f_opcode & instr_b1_eq_30; o_opcode_x86_RSM =
//  is_0f_opcode & instr_b1_eq_aa.
// ============================================================================

module dec_x86_opcode_p5 (
    output logic              o_opcode_x86_RDTSC,  // read_time_stamp_counter
    output logic              o_opcode_x86_RDMSR,  // read_from_model_specific_reg
    output logic              o_opcode_x86_WRMSR,  // write_to_model_specific_register
    output logic              o_opcode_x86_RSM,    // resume_from_system_management_mode
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // Pentium (P5) new instructions

    // Instruction field comparisons.
    wire logic instr_b1_eq_30 = (i_instruction[1][ 7: 0] == 8'b0011_0000);
    wire logic instr_b1_eq_31 = (i_instruction[1][ 7: 0] == 8'b0011_0001);
    wire logic instr_b1_eq_32 = (i_instruction[1][ 7: 0] == 8'b0011_0010);
    wire logic instr_b1_eq_aa = (i_instruction[1][ 7: 0] == 8'b1010_1010);

    // Shared two-byte escape predicate.
    wire logic is_0f_opcode = (i_instruction[0][ 7: 0] == 8'b0000_1111);

    // ============================================================
    // Processor identification and counters
    // ============================================================
    assign o_opcode_x86_RDTSC = is_0f_opcode & instr_b1_eq_31; // read_time_stamp_counter

    // ============================================================
    // Model specific registers
    // ============================================================
    assign o_opcode_x86_RDMSR = is_0f_opcode & instr_b1_eq_32; // read_from_model_specific_reg
    assign o_opcode_x86_WRMSR = is_0f_opcode & instr_b1_eq_30; // write_to_model_specific_register

    // ============================================================
    // System entry and management
    // ============================================================
    assign o_opcode_x86_RSM = is_0f_opcode & instr_b1_eq_aa; // resume_from_system_management_mode

endmodule
