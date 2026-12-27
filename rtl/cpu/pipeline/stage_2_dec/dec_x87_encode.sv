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
//  File        : dec_x87_encode.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Map x87 opcode/operand decode flags to EXE_X87 sub-opcodes
// ----------------------------------------------------------------------------
//  Module Overview:
//  Maps decoded x87 opcode and operand flags to EXE_X87 sub-opcodes.
// ============================================================================

`include "openx86_defs.h.sv"

module dec_x87_encode (
    output logic         o_x87_any,
    output logic [ 5: 0] o_x87_exe_subop,
    output logic         o_x87_mem_access,
    output logic         o_x87_is_store,

    input  logic         i_opcode_x87_FLD_load_real,
    input  logic         i_opcode_x87_FST_store_real,
    input  logic         i_opcode_x87_FSTP_store_pop_real,
    input  logic         i_opcode_x87_FILD_load_int,
    input  logic         i_opcode_x87_FIST_store_int,
    input  logic         i_opcode_x87_FISTP_store_pop_int,
    input  logic         i_opcode_x87_FADD,
    input  logic         i_opcode_x87_FMUL,
    input  logic         i_opcode_x87_FCOM,
    input  logic         i_opcode_x87_FCOMP,
    input  logic         i_opcode_x87_FSUB,
    input  logic         i_opcode_x87_FSUBR,
    input  logic         i_opcode_x87_FDIV,
    input  logic         i_opcode_x87_FDIVR,
    input  logic         i_opcode_x87_FLD_STi,
    input  logic         i_opcode_x87_FXCH,
    input  logic         i_opcode_x87_FST_STi,
    input  logic         i_opcode_x87_FINIT,
    input  logic         i_opcode_x87_FCLEX,
    input  logic         i_op_x87_is_memory
);

    logic arithmetic_opcode;
    logic load_memory_opcode;
    logic store_memory_opcode;
    logic store_pop_memory_opcode;
    logic arithmetic_before_load;
    logic memory_store_selected;
    assign arithmetic_opcode       = i_opcode_x87_FADD | i_opcode_x87_FSUB | i_opcode_x87_FSUBR |
                               i_opcode_x87_FMUL | i_opcode_x87_FDIV | i_opcode_x87_FDIVR |
                               i_opcode_x87_FCOM | i_opcode_x87_FCOMP;
    assign load_memory_opcode      = i_opcode_x87_FLD_load_real | i_opcode_x87_FILD_load_int;
    assign store_memory_opcode     = i_opcode_x87_FST_store_real | i_opcode_x87_FIST_store_int;
    assign store_pop_memory_opcode = i_opcode_x87_FSTP_store_pop_real | i_opcode_x87_FISTP_store_pop_int;
    assign arithmetic_before_load = i_opcode_x87_FADD | i_opcode_x87_FSUB | i_opcode_x87_FSUBR |
                                    i_opcode_x87_FMUL | i_opcode_x87_FDIV | i_opcode_x87_FDIVR;
    // Stores follow arithmetic and loads in the original opcode priority.
    assign memory_store_selected = !(arithmetic_before_load | load_memory_opcode | i_opcode_x87_FLD_STi) &&
                                   (store_memory_opcode | store_pop_memory_opcode);
    assign o_x87_any        = arithmetic_opcode | load_memory_opcode | store_memory_opcode |
                              store_pop_memory_opcode | i_opcode_x87_FLD_STi | i_opcode_x87_FST_STi |
                              i_opcode_x87_FXCH | i_opcode_x87_FINIT | i_opcode_x87_FCLEX;
    assign o_x87_mem_access = i_op_x87_is_memory &&
                              (arithmetic_opcode | load_memory_opcode | memory_store_selected);
    assign o_x87_is_store   = i_op_x87_is_memory && memory_store_selected;
    assign o_x87_exe_subop =
        (i_opcode_x87_FINIT | i_opcode_x87_FCLEX) ? (i_opcode_x87_FINIT ? `EXE_X87_FINIT : `EXE_X87_FCLEX) :
        i_opcode_x87_FADD                         ? `EXE_X87_FADD :
        i_opcode_x87_FSUB                         ? `EXE_X87_FSUB :
        i_opcode_x87_FSUBR                        ? `EXE_X87_FSUBR :
        i_opcode_x87_FMUL                         ? `EXE_X87_FMUL :
        i_opcode_x87_FDIV                         ? `EXE_X87_FDIV :
        i_opcode_x87_FDIVR                        ? `EXE_X87_FDIVR :
        load_memory_opcode                        ? (i_opcode_x87_FILD_load_int ? `EXE_X87_FILD : `EXE_X87_FLD) :
        i_opcode_x87_FLD_STi                      ? `EXE_X87_FLD_STI :
        store_memory_opcode                       ? (i_opcode_x87_FIST_store_int ? `EXE_X87_FIST : `EXE_X87_FST) :
        store_pop_memory_opcode                   ? (i_opcode_x87_FISTP_store_pop_int ?
                                                  `EXE_X87_FISTP : `EXE_X87_FSTP) :
        i_opcode_x87_FST_STi                      ? `EXE_X87_FST :
        i_opcode_x87_FXCH                         ? `EXE_X87_FXCH :
        i_opcode_x87_FCOM                         ? `EXE_X87_FCOM :
        i_opcode_x87_FCOMP                        ? `EXE_X87_FCOMP : `EXE_X87_NOP;

endmodule
