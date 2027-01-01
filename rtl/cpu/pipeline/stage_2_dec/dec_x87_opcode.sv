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
//  File       : dec_x87_opcode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 opcode decoder producing one-hot selects for the supported
//  floating-point instruction set.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_opcode_x87_FLD, o_opcode_x87_FST,
//  o_opcode_x87_FSTP, o_opcode_x87_FILD, o_opcode_x87_FIST,
//  o_opcode_x87_FISTP, o_opcode_x87_FADD, among others.
//
//  Continuous assignments include o_opcode_x87_FADD = (opcode_is_d8 &&
//  modrm_reg_is_000); o_opcode_x87_FMUL = (opcode_is_d8 && modrm_reg_is_001);
//  o_opcode_x87_FCOM = (opcode_is_d8 && modrm_reg_is_010); o_opcode_x87_FCOMP
//  = (opcode_is_d8 && modrm_reg_is_011); o_opcode_x87_FSUB = (opcode_is_d8 &&
//  modrm_reg_is_100).
// ============================================================================

module dec_x87_opcode (
    // =========================
    // x87 basic data transfer
    // =========================
    output logic              o_opcode_x87_FLD,      // load_real
    output logic              o_opcode_x87_FST,      // store_real
    output logic              o_opcode_x87_FSTP,     // store_pop_real
    output logic              o_opcode_x87_FILD,     // load_int
    output logic              o_opcode_x87_FIST,     // store_int
    output logic              o_opcode_x87_FISTP,    // store_pop_int

    // =========================
    // x87 arithmetic
    // =========================
    output logic              o_opcode_x87_FADD, // Opcode x87 fadd
    output logic              o_opcode_x87_FMUL, // Opcode x87 fmul
    output logic              o_opcode_x87_FCOM, // Opcode x87 fcom
    output logic              o_opcode_x87_FCOMP, // Opcode x87 fcomp
    output logic              o_opcode_x87_FSUB, // Opcode x87 fsub
    output logic              o_opcode_x87_FSUBR, // Opcode x87 fsubr
    output logic              o_opcode_x87_FDIV, // Opcode x87 fdiv
    output logic              o_opcode_x87_FDIVR, // Opcode x87 fdivr

    // =========================
    // x87 register stack ops
    // =========================
    output logic              o_opcode_x87_FLD_STi, // Opcode x87 fld s ti
    output logic              o_opcode_x87_FXCH, // Opcode x87 fxch
    output logic              o_opcode_x87_FFREE, // Opcode x87 ffree
    output logic              o_opcode_x87_FST_STi, // Opcode x87 fst s ti

    // =========================
    // control / status
    // =========================
    output logic              o_opcode_x87_FINCSTP, // Opcode x87 fincstp
    output logic              o_opcode_x87_FDECSTP, // Opcode x87 fdecstp
    output logic              o_opcode_x87_FINIT, // Opcode x87 finit
    output logic              o_opcode_x87_FCLEX, // Opcode x87 fclex
    output logic              o_opcode_x87_FNSTSW, // Opcode x87 fnstsw

    // =========================
    // input
    // =========================
    input  logic [3: 0][7: 0] i_instruction // Instruction
);

    // ============================================================
    // intermediate signals
    // ============================================================

    // Instruction field comparisons.
    wire logic instr_b1_eq_e0 = (i_instruction[1] == 8'hE0);
    wire logic instr_b1_eq_e2 = (i_instruction[1] == 8'hE2);
    wire logic instr_b1_eq_e3 = (i_instruction[1] == 8'hE3);
    wire logic instr_b1_eq_f6 = (i_instruction[1] == 8'hF6);
    wire logic instr_b1_eq_f7 = (i_instruction[1] == 8'hF7);

    wire logic [ 2: 0] modrm_reg        = i_instruction[1][ 5: 3];
    wire logic [ 1: 0] mod              = i_instruction[1][ 7: 6];
    wire logic         opcode_is_d8     = (i_instruction[0] == 8'hD8);
    wire logic         opcode_is_d9     = (i_instruction[0] == 8'hD9);
    wire logic         opcode_is_db     = (i_instruction[0] == 8'hDB);
    wire logic         opcode_is_dd     = (i_instruction[0] == 8'hDD);
    wire logic         opcode_is_df     = (i_instruction[0] == 8'hDF);
    wire logic         modrm_mod_is_11  = (mod == 2'b11);
    wire logic         modrm_reg_is_000 = (modrm_reg == 3'b000);
    wire logic         modrm_reg_is_001 = (modrm_reg == 3'b001);
    wire logic         modrm_reg_is_010 = (modrm_reg == 3'b010);
    wire logic         modrm_reg_is_011 = (modrm_reg == 3'b011);
    wire logic         modrm_reg_is_100 = (modrm_reg == 3'b100);
    wire logic         modrm_reg_is_101 = (modrm_reg == 3'b101);
    wire logic         modrm_reg_is_110 = (modrm_reg == 3'b110);
    wire logic         modrm_reg_is_111 = (modrm_reg == 3'b111);

    // ============================================================
    // Arithmetic and comparison
    // ============================================================
    assign o_opcode_x87_FADD  = (opcode_is_d8 && modrm_reg_is_000);
    assign o_opcode_x87_FMUL  = (opcode_is_d8 && modrm_reg_is_001);
    assign o_opcode_x87_FCOM  = (opcode_is_d8 && modrm_reg_is_010);
    assign o_opcode_x87_FCOMP = (opcode_is_d8 && modrm_reg_is_011);
    assign o_opcode_x87_FSUB  = (opcode_is_d8 && modrm_reg_is_100);
    assign o_opcode_x87_FSUBR = (opcode_is_d8 && modrm_reg_is_101);
    assign o_opcode_x87_FDIV  = (opcode_is_d8 && modrm_reg_is_110);
    assign o_opcode_x87_FDIVR = (opcode_is_d8 && modrm_reg_is_111);

    // ============================================================
    // Floating point data transfer
    // ============================================================
    assign o_opcode_x87_FLD   = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_000); // load_real
    assign o_opcode_x87_FST   = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_010); // store_real
    assign o_opcode_x87_FSTP  = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_011); // store_pop_real
    assign o_opcode_x87_FILD  = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_000); // load_int
    assign o_opcode_x87_FIST  = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_010); // store_int
    assign o_opcode_x87_FISTP = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_011); // store_pop_int

    // ============================================================
    // Register stack operations
    // ============================================================
    assign o_opcode_x87_FLD_STi = (opcode_is_d9 && modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FXCH    = (opcode_is_d9 && modrm_mod_is_11 && modrm_reg_is_001);
    assign o_opcode_x87_FST_STi = (opcode_is_dd && modrm_mod_is_11 && modrm_reg_is_010);
    assign o_opcode_x87_FFREE   = (opcode_is_dd && modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FINCSTP = (opcode_is_d9 && instr_b1_eq_f7);
    assign o_opcode_x87_FDECSTP = (opcode_is_d9 && instr_b1_eq_f6);

    // ============================================================
    // Control and status
    // ============================================================
    assign o_opcode_x87_FINIT  = (opcode_is_db && instr_b1_eq_e3);
    assign o_opcode_x87_FCLEX  = (opcode_is_db && instr_b1_eq_e2);
    assign o_opcode_x87_FNSTSW = (opcode_is_df && instr_b1_eq_e0);

endmodule
