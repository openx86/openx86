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
//  File        : dec_x87_opcode.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x87_opcode module
// ----------------------------------------------------------------------------
//  Module Overview:
//  x87 opcode decoder producing one-hot selects for the supported
//  floating-point instruction set.
// ============================================================================

module dec_x87_opcode (
    // =========================
    // x87 basic data transfer
    // =========================
    output logic                o_opcode_x87_FLD_load_real,
    output logic                o_opcode_x87_FST_store_real,
    output logic                o_opcode_x87_FSTP_store_pop_real,
    output logic                o_opcode_x87_FILD_load_int,
    output logic                o_opcode_x87_FIST_store_int,
    output logic                o_opcode_x87_FISTP_store_pop_int,

    // =========================
    // x87 arithmetic
    // =========================
    output logic                o_opcode_x87_FADD,
    output logic                o_opcode_x87_FMUL,
    output logic                o_opcode_x87_FCOM,
    output logic                o_opcode_x87_FCOMP,
    output logic                o_opcode_x87_FSUB,
    output logic                o_opcode_x87_FSUBR,
    output logic                o_opcode_x87_FDIV,
    output logic                o_opcode_x87_FDIVR,

    // =========================
    // x87 register stack ops
    // =========================
    output logic                o_opcode_x87_FLD_STi,
    output logic                o_opcode_x87_FXCH,
    output logic                o_opcode_x87_FFREE,
    output logic                o_opcode_x87_FST_STi,

    // =========================
    // control / status
    // =========================
    output logic                o_opcode_x87_FINCSTP,
    output logic                o_opcode_x87_FDECSTP,
    output logic                o_opcode_x87_FINIT,
    output logic                o_opcode_x87_FCLEX,
    output logic                o_opcode_x87_FNSTSW,

    // =========================
    // input
    // =========================
    input  logic [ 3: 0][ 7: 0] i_instruction
);

    // ============================================================
    // intermediate signals
    // ============================================================
    logic [ 2: 0] modrm_reg;
    logic [ 1: 0] mod;

    assign modrm_reg = i_instruction[1][ 5: 3];
    assign mod       = i_instruction[1][ 7: 6];
    logic         opcode_is_d8;
    logic         opcode_is_d9;
    logic         opcode_is_db;
    logic         opcode_is_dd;
    logic         opcode_is_df;
    logic         modrm_mod_is_11;
    logic         modrm_reg_is_000;
    logic         modrm_reg_is_001;
    logic         modrm_reg_is_010;
    logic         modrm_reg_is_011;
    logic         modrm_reg_is_100;
    logic         modrm_reg_is_101;
    logic         modrm_reg_is_110;
    logic         modrm_reg_is_111;
    assign opcode_is_d8     = (i_instruction[0] == 8'hD8);
    assign opcode_is_d9     = (i_instruction[0] == 8'hD9);
    assign opcode_is_db     = (i_instruction[0] == 8'hDB);
    assign opcode_is_dd     = (i_instruction[0] == 8'hDD);
    assign opcode_is_df     = (i_instruction[0] == 8'hDF);
    assign modrm_mod_is_11  = (mod == 2'b11);
    assign modrm_reg_is_000 = (modrm_reg == 3'b000);
    assign modrm_reg_is_001 = (modrm_reg == 3'b001);
    assign modrm_reg_is_010 = (modrm_reg == 3'b010);
    assign modrm_reg_is_011 = (modrm_reg == 3'b011);
    assign modrm_reg_is_100 = (modrm_reg == 3'b100);
    assign modrm_reg_is_101 = (modrm_reg == 3'b101);
    assign modrm_reg_is_110 = (modrm_reg == 3'b110);
    assign modrm_reg_is_111 = (modrm_reg == 3'b111);

    assign o_opcode_x87_FADD  = (opcode_is_d8 && modrm_reg_is_000);
    assign o_opcode_x87_FMUL  = (opcode_is_d8 && modrm_reg_is_001);
    assign o_opcode_x87_FCOM  = (opcode_is_d8 && modrm_reg_is_010);
    assign o_opcode_x87_FCOMP = (opcode_is_d8 && modrm_reg_is_011);
    assign o_opcode_x87_FSUB  = (opcode_is_d8 && modrm_reg_is_100);
    assign o_opcode_x87_FSUBR = (opcode_is_d8 && modrm_reg_is_101);
    assign o_opcode_x87_FDIV  = (opcode_is_d8 && modrm_reg_is_110);
    assign o_opcode_x87_FDIVR = (opcode_is_d8 && modrm_reg_is_111);

    assign o_opcode_x87_FLD_load_real       = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FST_store_real      = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_010);
    assign o_opcode_x87_FSTP_store_pop_real = (opcode_is_d9 && !modrm_mod_is_11 && modrm_reg_is_011);
    assign o_opcode_x87_FLD_STi             = (opcode_is_d9 && modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FXCH                = (opcode_is_d9 && modrm_mod_is_11 && modrm_reg_is_001);
    assign o_opcode_x87_FINIT               = (opcode_is_db && i_instruction[1] == 8'hE3);
    assign o_opcode_x87_FCLEX               = (opcode_is_db && i_instruction[1] == 8'hE2);

    assign o_opcode_x87_FILD_load_int       = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FIST_store_int      = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_010);
    assign o_opcode_x87_FISTP_store_pop_int = ((opcode_is_db || opcode_is_df) && !modrm_mod_is_11 && modrm_reg_is_011);

    assign o_opcode_x87_FST_STi = (opcode_is_dd && modrm_mod_is_11 && modrm_reg_is_010);
    assign o_opcode_x87_FFREE   = (opcode_is_dd && modrm_mod_is_11 && modrm_reg_is_000);
    assign o_opcode_x87_FINCSTP = (opcode_is_d9 && i_instruction[1] == 8'hF7);
    assign o_opcode_x87_FDECSTP = (opcode_is_d9 && i_instruction[1] == 8'hF6);
    assign o_opcode_x87_FNSTSW  = (opcode_is_df && i_instruction[1] == 8'hE0);

endmodule
