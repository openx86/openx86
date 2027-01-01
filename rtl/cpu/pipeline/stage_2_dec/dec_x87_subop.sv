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
//  File       : dec_x87_subop.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Resolve x87 special encodings and memory attributes.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction, i_encoded_subop,
//  i_encoded_mem_access and i_encoded_is_store.
//
//  The output interface includes o_x87_exe_subop, o_x87_mem64, o_x87_int_mem,
//  o_x87_opcode, o_x87_mem_access and o_x87_is_store.
//
//  Continuous assignments include o_x87_mem64 = x87_mem64; o_x87_int_mem =
//  x87_int_mem; o_x87_opcode = {opcode_byte[2: 0], modrm_byte}.
// ============================================================================

`include "openx86_defs.h.sv"

module dec_x87_subop (
    input  logic [3: 0][7: 0] i_instruction, // Instruction
    input  logic [5: 0]       i_encoded_subop, // Encoded subop
    input  logic              i_encoded_mem_access, // Encoded memory access
    input  logic              i_encoded_is_store, // Encoded is store
    output logic [5: 0]       o_x87_exe_subop, // X87 exe subop
    output logic              o_x87_mem64, // X87 mem64
    output logic [1: 0]       o_x87_int_mem, // X87 interrupt memory
    output logic [10: 0]      o_x87_opcode, // X87 opcode
    output logic              o_x87_mem_access, // X87 memory access
    output logic              o_x87_is_store // X87 is store
);
    wire logic [ 7: 0] opcode_byte     = i_instruction[0];
    wire logic [ 7: 0] modrm_byte      = i_instruction[1];
    wire logic [ 2: 0] modrm_reg       = modrm_byte[5: 3];
    wire logic         modrm_is_memory = modrm_byte[7: 6] != 2'b11;
    wire logic         base_fchs       = {opcode_byte, modrm_byte} == 16'hd9e0;
    wire logic         base_fabs       = {opcode_byte, modrm_byte} == 16'hd9e1;
    wire logic         base_ftst       = {opcode_byte, modrm_byte} == 16'hd9e4;
    wire logic         base_fxam       = {opcode_byte, modrm_byte} == 16'hd9e5;
    wire logic         base_fxtract    = {opcode_byte, modrm_byte} == 16'hd9f4;
    wire logic         base_fprem1     = {opcode_byte, modrm_byte} == 16'hd9f5;
    wire logic         base_fprem      = {opcode_byte, modrm_byte} == 16'hd9f8;
    wire logic         base_fscale     = {opcode_byte, modrm_byte} == 16'hd9fd;
    wire logic         base_fld1       = {opcode_byte, modrm_byte} == 16'hd9e8;
    wire logic         base_fldl2t     = {opcode_byte, modrm_byte} == 16'hd9e9;
    wire logic         base_fldl2e     = {opcode_byte, modrm_byte} == 16'hd9ea;
    wire logic         base_fldpi      = {opcode_byte, modrm_byte} == 16'hd9eb;
    wire logic         base_fldlg2     = {opcode_byte, modrm_byte} == 16'hd9ec;
    wire logic         base_fldln2     = {opcode_byte, modrm_byte} == 16'hd9ed;
    wire logic         base_fldz       = {opcode_byte, modrm_byte} == 16'hd9ee;
    wire logic         base_fsqrt      = {opcode_byte, modrm_byte} == 16'hd9fa;
    wire logic         base_fnop       = {opcode_byte, modrm_byte} == 16'hd9f0 ||
                       {opcode_byte, modrm_byte} == 16'hd9f1 ||
                       {opcode_byte, modrm_byte} == 16'hd9f2 ||
                       {opcode_byte, modrm_byte} == 16'hd9f3 ||
                       {opcode_byte, modrm_byte} == 16'hd9f9 ||
                       {opcode_byte, modrm_byte} == 16'hd9fb ||
                       {opcode_byte, modrm_byte} == 16'hd9fe ||
                       {opcode_byte, modrm_byte} == 16'hd9ff;
    wire logic base_frndint            = {opcode_byte, modrm_byte} == 16'hd9fc;
    wire logic base_fdecstp            = {opcode_byte, modrm_byte} == 16'hd9f6;
    wire logic base_fincstp            = {opcode_byte, modrm_byte} == 16'hd9f7;
    wire logic base_valid              = base_fchs || base_fabs || base_ftst || base_fxam ||
                        base_fxtract || base_fprem1 || base_fprem || base_fscale ||
                        base_fld1 || base_fldl2t || base_fldl2e || base_fldpi ||
                        base_fldlg2 || base_fldln2 || base_fldz || base_fsqrt ||
                        base_fnop || base_frndint || base_fdecstp || base_fincstp;
    // Base encodings are mutually exclusive, so their suboperations can be ORed.
    wire logic [ 5: 0] base_subop =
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
    wire logic dc_de_register                     = (opcode_byte == 8'hDC || opcode_byte == 8'hDE) && !modrm_is_memory;
    wire logic dc_de_valid                        = modrm_reg == 3'b000 || modrm_reg == 3'b001 ||
                            modrm_reg == 3'b100 || modrm_reg == 3'b101 ||
                            modrm_reg == 3'b110 || modrm_reg == 3'b111;
    wire logic [ 5: 0] dc_de_subop                =
        modrm_reg == 3'b000 ? (opcode_byte == 8'hDE ? `EXE_X87_FADDP : `EXE_X87_FADD_STI) :
        modrm_reg == 3'b001 ? (opcode_byte == 8'hDE ? `EXE_X87_FMULP : `EXE_X87_FMUL_STI) :
        modrm_reg == 3'b100 ? (opcode_byte == 8'hDE ? `EXE_X87_FSUBRP : `EXE_X87_FSUBR_STI) :
        modrm_reg == 3'b101 ? (opcode_byte == 8'hDE ? `EXE_X87_FSUBP : `EXE_X87_FSUB_STI) :
        modrm_reg == 3'b110 ? (opcode_byte == 8'hDE ? `EXE_X87_FDIVRP : `EXE_X87_FDIVR_STI) :
        modrm_reg == 3'b111 ? (opcode_byte == 8'hDE ? `EXE_X87_FDIVP : `EXE_X87_FDIV_STI) :
        `EXE_X87_NOP;
    wire logic register_nop                       = {opcode_byte, modrm_byte} == 16'hD9D0 ||
                          {opcode_byte, modrm_byte} == 16'hDBE0 ||
                          {opcode_byte, modrm_byte} == 16'hDBE1 ||
                          {opcode_byte, modrm_byte} == 16'hDBE4;
    wire logic register_free                      = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11000;
    wire logic register_store_pop                 = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11011;
    wire logic register_unordered_compare         = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11100;
    wire logic register_unordered_compare_pop     = opcode_byte == 8'hDD && modrm_byte[7: 3] == 5'b11101;
    wire logic register_compare_pop_pop           = {opcode_byte, modrm_byte} == 16'hDED9;
    wire logic register_unordered_compare_pop_pop = {opcode_byte, modrm_byte} == 16'hDAE9;
    wire logic register_compare_integer           = (opcode_byte == 8'hDB || opcode_byte == 8'hDF) &&
                                      modrm_byte[7: 3] == 5'b11110;
    wire logic register_unordered_compare_integer = (opcode_byte == 8'hDB || opcode_byte == 8'hDF) &&
                                                modrm_byte[7: 3] == 5'b11101;
    wire logic register_special_valid             = register_nop || register_free || register_store_pop ||
                                    register_unordered_compare || register_unordered_compare_pop ||
                                    register_compare_pop_pop || register_unordered_compare_pop_pop ||
                                    register_compare_integer || register_unordered_compare_integer;
    wire logic [ 5: 0] register_special_subop     =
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
    wire logic conditional_move                   = (opcode_byte == 8'hDA || opcode_byte == 8'hDB) &&
                              modrm_byte[7: 5] == 3'b110;
    wire logic x87_fldcw                          = opcode_byte == 8'hD9 && modrm_is_memory && modrm_reg == 3'b101;
    wire logic x87_fnstcw                         = opcode_byte == 8'hD9 && modrm_is_memory && modrm_reg == 3'b111;
    wire logic x87_fnstsw_mem                     = opcode_byte == 8'hDD && modrm_is_memory && modrm_reg == 3'b111;
    wire logic x87_fnstsw_ax                      = opcode_byte == 8'hDF && modrm_byte == 8'hE0;
    wire logic x87_env                            = (opcode_byte == 8'hD9 || opcode_byte == 8'hDD) && modrm_is_memory &&
                     (modrm_reg == 3'b100 || modrm_reg == 3'b110);
    wire logic x87_trunc_store                    = (opcode_byte == 8'hDB || opcode_byte == 8'hDD || opcode_byte == 8'hDF) &&
                             modrm_is_memory && modrm_reg == 3'b001;
    wire logic x87_mem64                          = modrm_is_memory &&
                       (opcode_byte == 8'hDC ||
                        (opcode_byte == 8'hDD && modrm_reg[2: 2] == 1'b0) ||
                        (opcode_byte == 8'hDF && modrm_reg[2: 2] == 1'b1) ||
                        (opcode_byte == 8'hDB && (modrm_reg == 3'b101 || modrm_reg == 3'b111)));
    wire logic [ 1: 0] x87_int_mem                = modrm_is_memory ?
                         (opcode_byte == 8'hDA ? 2'b10 : opcode_byte == 8'hDE ? 2'b01 : 2'b00) : 2'b00;
    wire logic         wide_memory                = (x87_mem64 || (|x87_int_mem)) && !x87_trunc_store;
    wire logic [ 5: 0] memory_arithmetic_subop    =
        modrm_reg == 3'b000 ? `EXE_X87_FADD :
        modrm_reg == 3'b001 ? `EXE_X87_FMUL :
        modrm_reg == 3'b010 ? `EXE_X87_FCOM :
        modrm_reg == 3'b011 ? `EXE_X87_FCOMP :
        modrm_reg == 3'b100 ? `EXE_X87_FSUB :
        modrm_reg == 3'b101 ? `EXE_X87_FSUBR :
        modrm_reg == 3'b110 ? `EXE_X87_FDIV :
        `EXE_X87_FDIVR;
    wire logic [ 5: 0] wide_subop                 =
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
    wire logic special_valid         = wide_memory || x87_trunc_store || x87_env || conditional_move ||
                           register_special_valid || (dc_de_register ? dc_de_valid : base_valid);
    wire logic [ 5: 0] special_subop =
        wide_memory            ? wide_subop :
        x87_trunc_store        ? `EXE_X87_NOP :
        x87_env                ? `EXE_X87_ENV :
        conditional_move       ? `EXE_X87_FCMOV :
        register_special_valid ? register_special_subop :
        dc_de_register         ? dc_de_subop : base_subop;
    // DF integer memory operations use the 16-bit execution variants.
    wire logic [ 5: 0] integer_16bit_subop =
        i_encoded_subop == `EXE_X87_FILD  ? `EXE_X87_FILD16 :
        i_encoded_subop == `EXE_X87_FIST  ? `EXE_X87_FIST16 :
        i_encoded_subop == `EXE_X87_FISTP ? `EXE_X87_FISTP16 : i_encoded_subop;
    assign o_x87_exe_subop                 =
        special_valid                         ? special_subop :
        x87_fldcw                             ? `EXE_X87_FLDCW :
        x87_fnstcw                            ? `EXE_X87_FSTCW :
        (x87_fnstsw_mem || x87_fnstsw_ax)     ? `EXE_X87_FSTSW :
        opcode_byte == 8'hDF                  ? integer_16bit_subop : i_encoded_subop;
    assign o_x87_mem64                     = x87_mem64;
    assign o_x87_int_mem                   = x87_int_mem;
    assign o_x87_opcode                    = {opcode_byte[2: 0], modrm_byte};
    assign o_x87_mem_access                = i_encoded_mem_access || x87_fldcw || x87_fnstcw || x87_env ||
                              x87_trunc_store || x87_fnstsw_mem || x87_mem64 || (|x87_int_mem);
    wire logic environment_store           = x87_env && modrm_reg == 3'b110;
    wire logic wide_memory_store           = x87_mem64 &&
        ((opcode_byte == 8'hDD && modrm_reg != 3'b000) ||
         (opcode_byte == 8'hDF && (modrm_reg == 3'b110 || modrm_reg == 3'b111)) ||
         (opcode_byte == 8'hDB && modrm_reg == 3'b111));
    assign o_x87_is_store                  = i_encoded_is_store || x87_fnstcw || x87_fnstsw_mem ||
                            x87_trunc_store || environment_store || wide_memory_store;
endmodule
