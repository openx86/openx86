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
//  File        : dec_x87_subop.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Resolve x87 special encodings and memory attributes
// ----------------------------------------------------------------------------
// ============================================================================

`include "openx86_defs.h.sv"

module dec_x87_subop (
    input  logic [ 3: 0][ 7: 0] i_instruction,
    input  logic [ 5: 0]        i_encoded_subop,
    input  logic                i_encoded_mem_access,
    input  logic                i_encoded_is_store,
    output logic [ 5: 0]        o_x87_exe_subop,
    output logic                o_x87_mem64,
    output logic [ 1: 0]        o_x87_int_mem,
    output logic [10: 0]        o_x87_opcode,
    output logic                o_x87_mem_access,
    output logic                o_x87_is_store
);
    logic [ 7: 0] opcode_byte;
    logic [ 7: 0] modrm_byte;
    logic [ 2: 0] modrm_reg;
    logic         modrm_is_memory;
    logic         x87_mem64;
    logic [ 1: 0] x87_int_mem;
    logic         x87_fldcw;
    logic         x87_fnstcw;
    logic         x87_fnstsw_mem;
    logic         x87_fnstsw_ax;
    logic         x87_env;
    logic         x87_trunc_store;
    logic         base_valid;
    logic [ 5: 0] base_subop;
    logic         dc_de_register;
    logic         dc_de_valid;
    logic [ 5: 0] dc_de_subop;
    logic         register_special_valid;
    logic [ 5: 0] register_special_subop;
    logic         conditional_move;
    logic         wide_memory;
    logic [ 5: 0] memory_arithmetic_subop;
    logic [ 5: 0] wide_subop;
    logic         environment_store;
    logic         wide_memory_store;
    logic [ 5: 0] integer_16bit_subop;
    logic         special_valid;
    logic [ 5: 0] special_subop;
    logic         base_fchs;
    logic         base_fabs;
    logic         base_ftst;
    logic         base_fxam;
    logic         base_fxtract;
    logic         base_fprem1;
    logic         base_fprem;
    logic         base_fscale;
    logic         base_fld1;
    logic         base_fldl2t;
    logic         base_fldl2e;
    logic         base_fldpi;
    logic         base_fldlg2;
    logic         base_fldln2;
    logic         base_fldz;
    logic         base_fsqrt;
    logic         base_fnop;
    logic         base_frndint;
    logic         base_fdecstp;
    logic         base_fincstp;
    assign opcode_byte = i_instruction[0];
    assign modrm_byte = i_instruction[1];
    assign modrm_reg = modrm_byte[5: 3];
    assign modrm_is_memory = modrm_byte[7: 6] != 2'b11;
    assign base_fchs = {opcode_byte, modrm_byte} == 16'hd9e0;
    assign base_fabs = {opcode_byte, modrm_byte} == 16'hd9e1;
    assign base_ftst = {opcode_byte, modrm_byte} == 16'hd9e4;
    assign base_fxam = {opcode_byte, modrm_byte} == 16'hd9e5;
    assign base_fxtract = {opcode_byte, modrm_byte} == 16'hd9f4;
    assign base_fprem1 = {opcode_byte, modrm_byte} == 16'hd9f5;
    assign base_fprem = {opcode_byte, modrm_byte} == 16'hd9f8;
    assign base_fscale = {opcode_byte, modrm_byte} == 16'hd9fd;
    assign base_fld1 = {opcode_byte, modrm_byte} == 16'hd9e8;
    assign base_fldl2t = {opcode_byte, modrm_byte} == 16'hd9e9;
    assign base_fldl2e = {opcode_byte, modrm_byte} == 16'hd9ea;
    assign base_fldpi = {opcode_byte, modrm_byte} == 16'hd9eb;
    assign base_fldlg2 = {opcode_byte, modrm_byte} == 16'hd9ec;
    assign base_fldln2 = {opcode_byte, modrm_byte} == 16'hd9ed;
    assign base_fldz = {opcode_byte, modrm_byte} == 16'hd9ee;
    assign base_fsqrt = {opcode_byte, modrm_byte} == 16'hd9fa;
    assign base_fnop = {opcode_byte, modrm_byte} == 16'hd9f0 ||
                       {opcode_byte, modrm_byte} == 16'hd9f1 ||
                       {opcode_byte, modrm_byte} == 16'hd9f2 ||
                       {opcode_byte, modrm_byte} == 16'hd9f3 ||
                       {opcode_byte, modrm_byte} == 16'hd9f9 ||
                       {opcode_byte, modrm_byte} == 16'hd9fb ||
                       {opcode_byte, modrm_byte} == 16'hd9fe ||
                       {opcode_byte, modrm_byte} == 16'hd9ff;
    assign base_frndint = {opcode_byte, modrm_byte} == 16'hd9fc;
    assign base_fdecstp = {opcode_byte, modrm_byte} == 16'hd9f6;
    assign base_fincstp = {opcode_byte, modrm_byte} == 16'hd9f7;
    assign base_valid = base_fchs || base_fabs || base_ftst || base_fxam ||
                        base_fxtract || base_fprem1 || base_fprem || base_fscale ||
                        base_fld1 || base_fldl2t || base_fldl2e || base_fldpi ||
                        base_fldlg2 || base_fldln2 || base_fldz || base_fsqrt ||
                        base_fnop || base_frndint || base_fdecstp || base_fincstp;
    // Base encodings are mutually exclusive, so their suboperations can be ORed.
    assign base_subop =
        ({6{base_fchs}} & `EXE_X87_FCHS) |
        ({6{base_fabs}} & `EXE_X87_FABS) |
        ({6{base_ftst}} & `EXE_X87_FTST) |
        ({6{base_fxam}} & `EXE_X87_FXAM) |
        ({6{base_fxtract}} & `EXE_X87_FXTRACT) |
        ({6{base_fprem1}} & `EXE_X87_FPREM1) |
        ({6{base_fprem}} & `EXE_X87_FPREM) |
        ({6{base_fscale}} & `EXE_X87_FSCALE) |
        ({6{base_fld1}} & `EXE_X87_FLD1) |
        ({6{base_fldl2t}} & `EXE_X87_FLDL2T) |
        ({6{base_fldl2e}} & `EXE_X87_FLDL2E) |
        ({6{base_fldpi}} & `EXE_X87_FLDPI) |
        ({6{base_fldlg2}} & `EXE_X87_FLDLG2) |
        ({6{base_fldln2}} & `EXE_X87_FLDLN2) |
        ({6{base_fldz}} & `EXE_X87_FLDZ) |
        ({6{base_fsqrt}} & `EXE_X87_FSQRT) |
        ({6{base_frndint}} & `EXE_X87_FRNDINT) |
        ({6{base_fdecstp}} & `EXE_X87_FDECSTP) |
        ({6{base_fincstp}} & `EXE_X87_FINCSTP) |
        ({6{base_fnop}} & `EXE_X87_FNOP);
    // DC/DE register arithmetic has a separate operand and pop encoding.
    assign dc_de_register = (opcode_byte == 8'hDC || opcode_byte == 8'hDE) && !modrm_is_memory;
    assign dc_de_valid = modrm_reg == 3'b000 || modrm_reg == 3'b001 ||
                            modrm_reg == 3'b100 || modrm_reg == 3'b101 ||
                            modrm_reg == 3'b110 || modrm_reg == 3'b111;
    assign dc_de_subop =
        modrm_reg == 3'b000 ? (opcode_byte == 8'hDE ? `EXE_X87_FADDP : `EXE_X87_FADD_STI) :
        modrm_reg == 3'b001 ? (opcode_byte == 8'hDE ? `EXE_X87_FMULP : `EXE_X87_FMUL_STI) :
        modrm_reg == 3'b100 ? (opcode_byte == 8'hDE ? `EXE_X87_FSUBRP : `EXE_X87_FSUBR_STI) :
        modrm_reg == 3'b101 ? (opcode_byte == 8'hDE ? `EXE_X87_FSUBP : `EXE_X87_FSUB_STI) :
        modrm_reg == 3'b110 ? (opcode_byte == 8'hDE ? `EXE_X87_FDIVRP : `EXE_X87_FDIVR_STI) :
        modrm_reg == 3'b111 ? (opcode_byte == 8'hDE ? `EXE_X87_FDIVP : `EXE_X87_FDIV_STI) :
        `EXE_X87_NOP;
    logic register_nop;
    logic register_free;
    logic register_store_pop;
    logic register_unordered_compare;
    logic register_unordered_compare_pop;
    logic register_compare_pop_pop;
    logic register_unordered_compare_pop_pop;
    logic register_compare_integer;
    logic register_unordered_compare_integer;
    assign register_nop = {opcode_byte, modrm_byte} == 16'hD9D0 ||
                          {opcode_byte, modrm_byte} == 16'hDBE0 ||
                          {opcode_byte, modrm_byte} == 16'hDBE1 ||
                          {opcode_byte, modrm_byte} == 16'hDBE4;
    assign register_free = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11000;
    assign register_store_pop = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11011;
    assign register_unordered_compare = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11100;
    assign register_unordered_compare_pop = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11101;
    assign register_compare_pop_pop = {opcode_byte, modrm_byte} == 16'hDED9;
    assign register_unordered_compare_pop_pop = {opcode_byte, modrm_byte} == 16'hDAE9;
    assign register_compare_integer = (opcode_byte == 8'hDB || opcode_byte == 8'hDF) &&
                                      modrm_byte[7: 3] == 5'b11110;
    assign register_unordered_compare_integer = (opcode_byte == 8'hDB || opcode_byte == 8'hDF) &&
                                                modrm_byte[7: 3] == 5'b11101;
    assign register_special_valid = register_nop || register_free || register_store_pop ||
                                    register_unordered_compare || register_unordered_compare_pop ||
                                    register_compare_pop_pop || register_unordered_compare_pop_pop ||
                                    register_compare_integer || register_unordered_compare_integer;
    assign register_special_subop =
        register_nop                           ? `EXE_X87_FNOP :
        register_store_pop                     ? `EXE_X87_FSTP :
        register_free                          ? `EXE_X87_FFREE :
        register_unordered_compare             ? `EXE_X87_FUCOM :
        register_unordered_compare_pop         ? `EXE_X87_FUCOMP :
        register_compare_pop_pop               ? `EXE_X87_FCOMPP :
        register_unordered_compare_pop_pop     ? `EXE_X87_FUCOMPP :
        register_compare_integer               ? (opcode_byte == 8'hDF ? `EXE_X87_FCOMIP : `EXE_X87_FCOMI) :
        register_unordered_compare_integer     ? (opcode_byte == 8'hDF ? `EXE_X87_FUCOMIP : `EXE_X87_FUCOMI) :
        `EXE_X87_NOP;
    assign conditional_move = (opcode_byte == 8'hDA || opcode_byte == 8'hDB) &&
                              modrm_byte[7: 5] == 3'b110;
    assign x87_fldcw = opcode_byte == 8'hD9 && modrm_is_memory && modrm_reg == 3'b101;
    assign x87_fnstcw = opcode_byte == 8'hD9 && modrm_is_memory && modrm_reg == 3'b111;
    assign x87_fnstsw_mem = opcode_byte == 8'hDD && modrm_is_memory && modrm_reg == 3'b111;
    assign x87_fnstsw_ax = opcode_byte == 8'hDF && modrm_byte == 8'hE0;
    assign x87_env = (opcode_byte == 8'hD9 || opcode_byte == 8'hDD) && modrm_is_memory &&
                     (modrm_reg == 3'b100 || modrm_reg == 3'b110);
    assign x87_trunc_store = (opcode_byte == 8'hDB || opcode_byte == 8'hDD || opcode_byte == 8'hDF) &&
                             modrm_is_memory && modrm_reg == 3'b001;
    assign x87_mem64 = modrm_is_memory &&
                       (opcode_byte == 8'hDC ||
                        (opcode_byte == 8'hDD && modrm_reg[2: 2] == 1'b0) ||
                        (opcode_byte == 8'hDF && modrm_reg[2: 2] == 1'b1) ||
                        (opcode_byte == 8'hDB && (modrm_reg == 3'b101 || modrm_reg == 3'b111)));
    assign x87_int_mem = modrm_is_memory ?
                         (opcode_byte == 8'hDA ? 2'b10 : opcode_byte == 8'hDE ? 2'b01 : 2'b00) : 2'b00;
    assign wide_memory = (x87_mem64 || (|x87_int_mem)) && !x87_trunc_store;
    assign memory_arithmetic_subop =
        modrm_reg == 3'b000 ? `EXE_X87_FADD :
        modrm_reg == 3'b001 ? `EXE_X87_FMUL :
        modrm_reg == 3'b010 ? `EXE_X87_FCOM :
        modrm_reg == 3'b011 ? `EXE_X87_FCOMP :
        modrm_reg == 3'b100 ? `EXE_X87_FSUB :
        modrm_reg == 3'b101 ? `EXE_X87_FSUBR :
        modrm_reg == 3'b110 ? `EXE_X87_FDIV :
        `EXE_X87_FDIVR;
    assign wide_subop =
        (opcode_byte == 8'hDC || (|x87_int_mem)) ? memory_arithmetic_subop :
        opcode_byte == 8'hDD ?
            (modrm_reg == 3'b000 ? `EXE_X87_FLD :
             modrm_reg == 3'b010 ? `EXE_X87_FST : `EXE_X87_FSTP) :
        opcode_byte == 8'hDB ?
            (modrm_reg == 3'b101 ? `EXE_X87_FLD80 : `EXE_X87_FSTP80) :
        modrm_reg == 3'b100 ? `EXE_X87_FBLD :
        modrm_reg == 3'b110 ? `EXE_X87_FBSTP :
        modrm_reg == 3'b101 ? `EXE_X87_FILD : `EXE_X87_FISTP;
    // Later special encodings override the base and register arithmetic decodes.
    assign special_valid = wide_memory || x87_trunc_store || x87_env || conditional_move ||
                           register_special_valid || (dc_de_register ? dc_de_valid : base_valid);
    assign special_subop =
        wide_memory            ? wide_subop :
        x87_trunc_store        ? `EXE_X87_NOP :
        x87_env                ? `EXE_X87_ENV :
        conditional_move       ? `EXE_X87_FCMOV :
        register_special_valid ? register_special_subop :
        dc_de_register         ? dc_de_subop : base_subop;
    // DF integer memory operations use the 16-bit execution variants.
    assign integer_16bit_subop =
        i_encoded_subop == `EXE_X87_FILD  ? `EXE_X87_FILD16 :
        i_encoded_subop == `EXE_X87_FIST  ? `EXE_X87_FIST16 :
        i_encoded_subop == `EXE_X87_FISTP ? `EXE_X87_FISTP16 : i_encoded_subop;
    assign o_x87_exe_subop =
        special_valid                         ? special_subop :
        x87_fldcw                             ? `EXE_X87_FLDCW :
        x87_fnstcw                            ? `EXE_X87_FSTCW :
        (x87_fnstsw_mem || x87_fnstsw_ax)     ? `EXE_X87_FSTSW :
        opcode_byte == 8'hDF                  ? integer_16bit_subop : i_encoded_subop;
    assign o_x87_mem64 = x87_mem64;
    assign o_x87_int_mem = x87_int_mem;
    assign o_x87_opcode = {opcode_byte[2: 0], modrm_byte};
    assign o_x87_mem_access = i_encoded_mem_access || x87_fldcw || x87_fnstcw || x87_env ||
                              x87_trunc_store || x87_fnstsw_mem || x87_mem64 || (|x87_int_mem);
    assign environment_store = x87_env && modrm_reg == 3'b110;
    assign wide_memory_store = x87_mem64 &&
        ((opcode_byte == 8'hDD && modrm_reg != 3'b000) ||
         (opcode_byte == 8'hDF && (modrm_reg == 3'b110 || modrm_reg == 3'b111)) ||
         (opcode_byte == 8'hDB && modrm_reg == 3'b111));
    assign o_x87_is_store = i_encoded_is_store || x87_fnstcw || x87_fnstsw_mem ||
                            x87_trunc_store || environment_store || wide_memory_store;
endmodule
