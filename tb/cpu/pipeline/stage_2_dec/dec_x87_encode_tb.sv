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
//  File        : dec_x87_encode_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x87_encode
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x87_encode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify x87 instruction encoding: FADD arithmetic encoding and FST store encoding
//    - Verify x87 sub-opcode and any summary signals
//  Test Flow:
//    1. Apply FADD instruction bytes and check the sub-opcode
//    2. Apply FST store instruction bytes and check the encoding
//    3. Summarize decode results
//  Key Checkpoints:
//    - FADD/FST encoding and sub-opcodes are correct
//    - The o_x87_any summary signal is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x87_encode_tb;

    logic i_opcode_x87_FLD_load_real;
    logic i_opcode_x87_FST_store_real;
    logic i_opcode_x87_FSTP_store_pop_real;
    logic i_opcode_x87_FILD_load_int;
    logic i_opcode_x87_FIST_store_int;
    logic i_opcode_x87_FISTP_store_pop_int;
    logic i_opcode_x87_FINIT;
    logic i_opcode_x87_FCLEX;
    logic i_opcode_x87_FADD;
    logic i_opcode_x87_FMUL;
    logic i_opcode_x87_FCOM;
    logic i_opcode_x87_FCOMP;
    logic i_opcode_x87_FSUB;
    logic i_opcode_x87_FSUBR;
    logic i_opcode_x87_FDIV;
    logic i_opcode_x87_FDIVR;
    logic i_opcode_x87_FLD_STi;
    logic i_opcode_x87_FXCH;
    logic i_opcode_x87_FST_STi;
    logic i_op_x87_is_memory;
    logic o_x87_any;
    logic [ 5: 0] o_x87_exe_subop;
    logic o_x87_mem_access;
    logic o_x87_is_store;

    dec_x87_encode u_dut (
        .o_x87_any                        (o_x87_any),
        .o_x87_exe_subop                  (o_x87_exe_subop),
        .o_x87_mem_access                 (o_x87_mem_access),
        .o_x87_is_store                   (o_x87_is_store),
        .i_opcode_x87_FLD_load_real       (i_opcode_x87_FLD_load_real),
        .i_opcode_x87_FST_store_real      (i_opcode_x87_FST_store_real),
        .i_opcode_x87_FSTP_store_pop_real (i_opcode_x87_FSTP_store_pop_real),
        .i_opcode_x87_FILD_load_int       (i_opcode_x87_FILD_load_int),
        .i_opcode_x87_FIST_store_int      (i_opcode_x87_FIST_store_int),
        .i_opcode_x87_FISTP_store_pop_int (i_opcode_x87_FISTP_store_pop_int),
        .i_opcode_x87_FADD                (i_opcode_x87_FADD),
        .i_opcode_x87_FMUL                (i_opcode_x87_FMUL),
        .i_opcode_x87_FCOM                (i_opcode_x87_FCOM),
        .i_opcode_x87_FCOMP               (i_opcode_x87_FCOMP),
        .i_opcode_x87_FSUB                (i_opcode_x87_FSUB),
        .i_opcode_x87_FSUBR               (i_opcode_x87_FSUBR),
        .i_opcode_x87_FDIV                (i_opcode_x87_FDIV),
        .i_opcode_x87_FDIVR               (i_opcode_x87_FDIVR),
        .i_opcode_x87_FLD_STi             (i_opcode_x87_FLD_STi),
        .i_opcode_x87_FXCH                (i_opcode_x87_FXCH),
        .i_opcode_x87_FST_STi             (i_opcode_x87_FST_STi),
        .i_opcode_x87_FINIT               (i_opcode_x87_FINIT),
        .i_opcode_x87_FCLEX               (i_opcode_x87_FCLEX),
        .i_op_x87_is_memory               (i_op_x87_is_memory)
    );

    // Map decoded x87 opcode hits to execution suboperations and memory flags.
    // Verification objectives:
    //   - Verify x87 instruction encoding: FADD arithmetic encoding and FST store encoding
    //   - Verify x87 sub-opcode and any summary signals
    // Key checkpoints:
    //   - FADD/FST encoding and sub-opcodes are correct
    //   - The o_x87_any summary signal is correct
    // Test sequence:
    //   - Drive the stimulus/control signals i_opcode_x87_FLD_load_real, i_opcode_x87_FST_store_real, i_opcode_x87_FSTP_store_pop_real, i_opcode_x87_FILD_load_int, i_opcode_x87_FIST_store_int, i_opcode_x87_FISTP_store_pop_int, i_opcode_x87_FADD, i_opcode_x87_FMUL, i_opcode_x87_FCOM, i_opcode_x87_FCOMP, i_opcode_x87_FSUB, i_opcode_x87_FSUBR, i_opcode_x87_FDIV, i_opcode_x87_FDIVR, i_opcode_x87_FLD_STi, i_opcode_x87_FXCH, i_opcode_x87_FST_STi, i_op_x87_is_memory to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin
        i_opcode_x87_FLD_load_real       = 1'b0;
        i_opcode_x87_FST_store_real      = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int       = 1'b0;
        i_opcode_x87_FIST_store_int      = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FINIT               = 1'b0;
        i_opcode_x87_FCLEX               = 1'b0;
        i_opcode_x87_FADD                = 1'b1;
        i_opcode_x87_FMUL                = 1'b0;
        i_opcode_x87_FCOM               = 1'b0;
        i_opcode_x87_FCOMP              = 1'b0;
        i_opcode_x87_FSUB               = 1'b0;
        i_opcode_x87_FSUBR              = 1'b0;
        i_opcode_x87_FDIV               = 1'b0;
        i_opcode_x87_FDIVR              = 1'b0;
        i_opcode_x87_FLD_STi            = 1'b0;
        i_opcode_x87_FXCH               = 1'b0;
        i_opcode_x87_FST_STi            = 1'b0;
        i_op_x87_is_memory              = 1'b0;
        #1;
        if (!o_x87_any || (o_x87_exe_subop !== `EXE_X87_FADD)) begin
            $display("FAIL FADD encode: any=%b subop=%0d", o_x87_any, o_x87_exe_subop);
            $finish(1);
        end

        i_opcode_x87_FADD           = 1'b0;
        i_opcode_x87_FST_store_real = 1'b1;
        i_op_x87_is_memory          = 1'b1;
        #1;
        if (!o_x87_any || !o_x87_mem_access || !o_x87_is_store) begin
            $display("FAIL FST memory encode");
            $finish(1);
        end

        i_opcode_x87_FST_store_real = 1'b0;
        i_op_x87_is_memory = 1'b0;
        i_opcode_x87_FINIT = 1'b1;
        #1;
        if (!o_x87_any || o_x87_exe_subop !== `EXE_X87_FINIT || o_x87_mem_access)
            $fatal(1, "FAIL FINIT encode");
        i_opcode_x87_FINIT = 1'b0;
        i_opcode_x87_FCLEX = 1'b1;
        #1;
        if (!o_x87_any || o_x87_exe_subop !== `EXE_X87_FCLEX || o_x87_mem_access)
            $fatal(1, "FAIL FCLEX encode");

        $display("PASS dec_x87_encode_tb");
        $finish;
    end

endmodule
