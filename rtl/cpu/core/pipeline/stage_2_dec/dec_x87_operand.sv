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
//  File       : dec_x87_operand.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 operand decoder classifying memory/stack forms, ST(i) index and memory
//  operand widths.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_opcode_x87_FLD, i_opcode_x87_FST,
//  i_opcode_x87_FSTP, i_opcode_x87_FILD, i_opcode_x87_FIST,
//  i_opcode_x87_FISTP, i_opcode_x87_FADD, among others.
//
//  The output interface includes o_op_x87_is_memory, o_op_x87_is_reg_stack,
//  o_op_x87_sti, o_op_x87_use_st0, o_op_x87_use_sti, o_op_x87_mem_real32,
//  o_op_x87_mem_real64, among others.
//
//  Continuous assignments include o_op_x87_is_memory = is_mem;
//  o_op_x87_is_reg_stack = is_reg; o_op_x87_sti = rm; o_op_x87_use_st0 =
//  is_reg; o_op_x87_use_sti = is_reg && (rm != 3'b000).
// ============================================================================

module dec_x87_operand (

    // =========================
    // operand type
    // =========================
    output logic              o_op_x87_is_memory, // Selects the x87 is memory operation
    output logic              o_op_x87_is_reg_stack, // Selects the x87 is register stack operation

    // =========================
    // stack operands
    // =========================
    output logic [2: 0]       o_op_x87_sti, // Selects the x87 STI operation
    output logic              o_op_x87_use_st0, // Selects the x87 use ST0 operation
    output logic              o_op_x87_use_sti, // Selects the x87 use STI operation

    // =========================
    // memory operand size/type
    // =========================
    output logic              o_op_x87_mem_real32, // Selects the x87 memory real32 operation
    output logic              o_op_x87_mem_real64, // Selects the x87 memory real64 operation
    output logic              o_op_x87_mem_int16, // Selects the x87 memory int16 operation
    output logic              o_op_x87_mem_int32, // Selects the x87 memory int32 operation
    output logic              o_op_x87_mem_int64, // Selects the x87 memory int64 operation
    output logic              o_op_x87_mem_bcd, // Selects the x87 memory bcd operation

    // =========================
    // control from opcode decoder
    // =========================
    input  logic              i_opcode_x87_FLD,       // load_real
    input  logic              i_opcode_x87_FST,       // store_real
    input  logic              i_opcode_x87_FSTP,      // store_pop_real
    input  logic              i_opcode_x87_FILD,      // load_int
    input  logic              i_opcode_x87_FIST,      // store_int
    input  logic              i_opcode_x87_FISTP,     // store_pop_int
    input  logic              i_opcode_x87_FADD, // Opcode x87 fadd
    input  logic              i_opcode_x87_FMUL, // Opcode x87 fmul
    input  logic              i_opcode_x87_FSUB, // Opcode x87 fsub
    input  logic              i_opcode_x87_FDIV, // Opcode x87 fdiv
    input  logic              i_opcode_x87_FLD_STi, // Opcode x87 fld s ti
    input  logic              i_opcode_x87_FXCH, // Opcode x87 fxch

    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // ============================================================
    // decode ModR/M
    // ============================================================

    wire logic [1: 0] mod       = i_instruction[1][7: 6];
    wire logic [2: 0] rm        = i_instruction[1][2: 0];
    wire logic [2: 0] reg_field = i_instruction[1][5: 3];

    wire logic is_mem = (mod != 2'b11);
    wire logic is_reg = (mod == 2'b11);

    // ============================================================
    // operand type classification
    // ============================================================
    assign o_op_x87_is_memory    = is_mem;
    assign o_op_x87_is_reg_stack = is_reg;

    // ============================================================
    // ST(i) decoding
    // ============================================================
    assign o_op_x87_sti     = rm;
    assign o_op_x87_use_st0 = is_reg;
    assign o_op_x87_use_sti = is_reg && (rm != 3'b000);

    // ============================================================
    // memory operand type (based on opcode group)
    // ============================================================
    assign o_op_x87_mem_real32 =
        i_opcode_x87_FLD |
        i_opcode_x87_FST |
        i_opcode_x87_FSTP;

    assign o_op_x87_mem_real64 =
        i_opcode_x87_FADD |
        i_opcode_x87_FMUL |
        i_opcode_x87_FSUB |
        i_opcode_x87_FDIV;

    assign o_op_x87_mem_int16 =
        i_opcode_x87_FILD |
        i_opcode_x87_FIST |
        i_opcode_x87_FISTP;

    assign o_op_x87_mem_int32 =
        i_opcode_x87_FILD;

    assign o_op_x87_mem_int64 =
        i_opcode_x87_FISTP;

    assign o_op_x87_mem_bcd = 1'b0; // reserved for FBLD/FBSTP extension

endmodule
