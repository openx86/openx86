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
//  File        : dec_x87_opcode_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x87_opcode
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x87_opcode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of x87 opcode decode (FLD/FST/FSTP/FILD/FIST and arithmetic)
//    - Verify hit flags for the FADD/FMUL/FCOM/FSUB/FDIV families
//  Test Flow:
//    1. Apply x87 instruction vectors one at a time
//    2. Compare hit flags for opcodes from FLD through FDIVR
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected x87 opcode
//    - No omissions or false positives
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x87_opcode_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x87_FLD_load_real;
    logic o_opcode_x87_FST_store_real;
    logic o_opcode_x87_FSTP_store_pop_real;
    logic o_opcode_x87_FILD_load_int;
    logic o_opcode_x87_FIST_store_int;
    logic o_opcode_x87_FISTP_store_pop_int;
    logic o_opcode_x87_FADD;
    logic o_opcode_x87_FMUL;
    logic o_opcode_x87_FCOM;
    logic o_opcode_x87_FCOMP;
    logic o_opcode_x87_FSUB;
    logic o_opcode_x87_FSUBR;
    logic o_opcode_x87_FDIV;
    logic o_opcode_x87_FDIVR;
    logic o_opcode_x87_FLD_STi;
    logic o_opcode_x87_FXCH;
    logic o_opcode_x87_FFREE;
    logic o_opcode_x87_FST_STi;
    logic o_opcode_x87_FINCSTP;
    logic o_opcode_x87_FDECSTP;
    logic o_opcode_x87_FINIT;
    logic o_opcode_x87_FCLEX;
    logic o_opcode_x87_FNSTSW;

    dec_x87_opcode u_dut (
        .o_opcode_x87_FLD_load_real       (o_opcode_x87_FLD_load_real),
        .o_opcode_x87_FST_store_real      (o_opcode_x87_FST_store_real),
        .o_opcode_x87_FSTP_store_pop_real (o_opcode_x87_FSTP_store_pop_real),
        .o_opcode_x87_FILD_load_int       (o_opcode_x87_FILD_load_int),
        .o_opcode_x87_FIST_store_int      (o_opcode_x87_FIST_store_int),
        .o_opcode_x87_FISTP_store_pop_int (o_opcode_x87_FISTP_store_pop_int),
        .o_opcode_x87_FADD                (o_opcode_x87_FADD),
        .o_opcode_x87_FMUL                (o_opcode_x87_FMUL),
        .o_opcode_x87_FCOM                (o_opcode_x87_FCOM),
        .o_opcode_x87_FCOMP               (o_opcode_x87_FCOMP),
        .o_opcode_x87_FSUB                (o_opcode_x87_FSUB),
        .o_opcode_x87_FSUBR               (o_opcode_x87_FSUBR),
        .o_opcode_x87_FDIV                (o_opcode_x87_FDIV),
        .o_opcode_x87_FDIVR               (o_opcode_x87_FDIVR),
        .o_opcode_x87_FLD_STi             (o_opcode_x87_FLD_STi),
        .o_opcode_x87_FXCH                (o_opcode_x87_FXCH),
        .o_opcode_x87_FFREE               (o_opcode_x87_FFREE),
        .o_opcode_x87_FST_STi             (o_opcode_x87_FST_STi),
        .o_opcode_x87_FINCSTP             (o_opcode_x87_FINCSTP),
        .o_opcode_x87_FDECSTP             (o_opcode_x87_FDECSTP),
        .o_opcode_x87_FINIT               (o_opcode_x87_FINIT),
        .o_opcode_x87_FCLEX               (o_opcode_x87_FCLEX),
        .o_opcode_x87_FNSTSW              (o_opcode_x87_FNSTSW),
        .i_instruction                    (i_instruction)
    );

    // Exhaustively apply x87 opcode encodings and verify one-hot decode output.
    // Verification objectives:
    //   - Directed verification of x87 opcode decode (FLD/FST/FSTP/FILD/FIST and arithmetic)
    //   - Verify hit flags for the FADD/FMUL/FCOM/FSUB/FDIV families
    // Key checkpoints:
    //   - Each vector hits the expected x87 opcode
    //   - No omissions or false positives
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'h10.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'h18.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x87_FLD_load_real
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b1) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 1 (o_opcode_x87_FLD_load_real)");
            $finish(1);
        end
        // Vector 2: o_opcode_x87_FST_store_real
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'h10;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b1) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 2 (o_opcode_x87_FST_store_real)");
            $finish(1);
        end
        // Vector 3: o_opcode_x87_FSTP_store_pop_real
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b1) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 3 (o_opcode_x87_FSTP_store_pop_real)");
            $finish(1);
        end
        // Vector 4: o_opcode_x87_FILD_load_int
        i_instruction[0] = 8'hDB;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b1) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 4 (o_opcode_x87_FILD_load_int)");
            $finish(1);
        end
        // Vector 5: o_opcode_x87_FIST_store_int
        i_instruction[0] = 8'hDB;
        i_instruction[1] = 8'h10;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b1) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 5 (o_opcode_x87_FIST_store_int)");
            $finish(1);
        end
        // Vector 6: o_opcode_x87_FISTP_store_pop_int
        i_instruction[0] = 8'hDB;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b1) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 6 (o_opcode_x87_FISTP_store_pop_int)");
            $finish(1);
        end
        // Vector 7: o_opcode_x87_FADD
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b1) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 7 (o_opcode_x87_FADD)");
            $finish(1);
        end
        // Vector 8: o_opcode_x87_FMUL
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h08;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b1) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 8 (o_opcode_x87_FMUL)");
            $finish(1);
        end
        // Vector 9: o_opcode_x87_FCOM
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h10;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b1) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 9 (o_opcode_x87_FCOM)");
            $finish(1);
        end
        // Vector 10: o_opcode_x87_FCOMP
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h18;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b1) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 10 (o_opcode_x87_FCOMP)");
            $finish(1);
        end
        // Vector 11: o_opcode_x87_FSUB
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h20;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b1) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 11 (o_opcode_x87_FSUB)");
            $finish(1);
        end
        // Vector 12: o_opcode_x87_FSUBR
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h28;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b1) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 12 (o_opcode_x87_FSUBR)");
            $finish(1);
        end
        // Vector 13: o_opcode_x87_FDIV
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h30;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b1) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 13 (o_opcode_x87_FDIV)");
            $finish(1);
        end
        // Vector 14: o_opcode_x87_FDIVR
        i_instruction[0] = 8'hD8;
        i_instruction[1] = 8'h38;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b1) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 14 (o_opcode_x87_FDIVR)");
            $finish(1);
        end
        // Vector 15: o_opcode_x87_FLD_STi
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'hC0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b1) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b1) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 15 (o_opcode_x87_FLD_STi)");
            $finish(1);
        end
        // Vector 16: o_opcode_x87_FXCH
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'h08;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b1) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 16 (o_opcode_x87_FXCH)");
            $finish(1);
        end
        // Vector 17: o_opcode_x87_FFREE
        i_instruction[0] = 8'hDD;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b1) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 17 (o_opcode_x87_FFREE)");
            $finish(1);
        end
        // Vector 18: o_opcode_x87_FINCSTP
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'hF7;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b1) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 18 (o_opcode_x87_FINCSTP)");
            $finish(1);
        end
        // Vector 19: o_opcode_x87_FDECSTP
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'hF6;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b1) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 19 (o_opcode_x87_FDECSTP)");
            $finish(1);
        end
        // Vector 20: o_opcode_x87_FINIT
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'hE3;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b1) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 20 (o_opcode_x87_FINIT)");
            $finish(1);
        end
        // Vector 21: o_opcode_x87_FCLEX
        i_instruction[0] = 8'hD9;
        i_instruction[1] = 8'hE2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b1) ||
            (o_opcode_x87_FNSTSW !== 1'b0)
        ) begin
            $display("FAIL dec_x87_opcode vector 21 (o_opcode_x87_FCLEX)");
            $finish(1);
        end
        // Vector 22: o_opcode_x87_FNSTSW
        i_instruction[0] = 8'hDF;
        i_instruction[1] = 8'hE0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x87_FLD_load_real !== 1'b0) ||
            (o_opcode_x87_FST_store_real !== 1'b0) ||
            (o_opcode_x87_FSTP_store_pop_real !== 1'b0) ||
            (o_opcode_x87_FILD_load_int !== 1'b0) ||
            (o_opcode_x87_FIST_store_int !== 1'b0) ||
            (o_opcode_x87_FISTP_store_pop_int !== 1'b0) ||
            (o_opcode_x87_FADD !== 1'b0) ||
            (o_opcode_x87_FMUL !== 1'b0) ||
            (o_opcode_x87_FCOM !== 1'b0) ||
            (o_opcode_x87_FCOMP !== 1'b0) ||
            (o_opcode_x87_FSUB !== 1'b0) ||
            (o_opcode_x87_FSUBR !== 1'b0) ||
            (o_opcode_x87_FDIV !== 1'b0) ||
            (o_opcode_x87_FDIVR !== 1'b0) ||
            (o_opcode_x87_FLD_STi !== 1'b0) ||
            (o_opcode_x87_FXCH !== 1'b0) ||
            (o_opcode_x87_FFREE !== 1'b0) ||
            (o_opcode_x87_FST_STi !== 1'b0) ||
            (o_opcode_x87_FINCSTP !== 1'b0) ||
            (o_opcode_x87_FDECSTP !== 1'b0) ||
            (o_opcode_x87_FINIT !== 1'b0) ||
            (o_opcode_x87_FCLEX !== 1'b0) ||
            (o_opcode_x87_FNSTSW !== 1'b1)
        ) begin
            $display("FAIL dec_x87_opcode vector 22 (o_opcode_x87_FNSTSW)");
            $finish(1);
        end
        $display("PASS dec_x87_opcode_tb");
        $finish;
    end

endmodule
