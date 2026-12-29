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
//  File       : dec_x87_encode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 00:54:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x87_encode, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x87_encode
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

    logic i_opcode_x87_FLD; // load_real
    logic i_opcode_x87_FST; // store_real
    logic i_opcode_x87_FSTP; // store_pop_real
    logic i_opcode_x87_FILD; // load_int
    logic i_opcode_x87_FIST; // store_int
    logic i_opcode_x87_FISTP; // store_pop_int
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
        .o_x87_any            (o_x87_any),
        .o_x87_exe_subop      (o_x87_exe_subop),
        .o_x87_mem_access     (o_x87_mem_access),
        .o_x87_is_store       (o_x87_is_store),
        .i_opcode_x87_FLD     (i_opcode_x87_FLD),
        .i_opcode_x87_FST     (i_opcode_x87_FST),
        .i_opcode_x87_FSTP    (i_opcode_x87_FSTP),
        .i_opcode_x87_FILD    (i_opcode_x87_FILD),
        .i_opcode_x87_FIST    (i_opcode_x87_FIST),
        .i_opcode_x87_FISTP   (i_opcode_x87_FISTP),
        .i_opcode_x87_FADD    (i_opcode_x87_FADD),
        .i_opcode_x87_FMUL    (i_opcode_x87_FMUL),
        .i_opcode_x87_FCOM    (i_opcode_x87_FCOM),
        .i_opcode_x87_FCOMP   (i_opcode_x87_FCOMP),
        .i_opcode_x87_FSUB    (i_opcode_x87_FSUB),
        .i_opcode_x87_FSUBR   (i_opcode_x87_FSUBR),
        .i_opcode_x87_FDIV    (i_opcode_x87_FDIV),
        .i_opcode_x87_FDIVR   (i_opcode_x87_FDIVR),
        .i_opcode_x87_FLD_STi (i_opcode_x87_FLD_STi),
        .i_opcode_x87_FXCH    (i_opcode_x87_FXCH),
        .i_opcode_x87_FST_STi (i_opcode_x87_FST_STi),
        .i_opcode_x87_FINIT   (i_opcode_x87_FINIT),
        .i_opcode_x87_FCLEX   (i_opcode_x87_FCLEX),
        .i_op_x87_is_memory   (i_op_x87_is_memory)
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
        i_opcode_x87_FLD     = 1'b0;
        i_opcode_x87_FST     = 1'b0;
        i_opcode_x87_FSTP    = 1'b0;
        i_opcode_x87_FILD    = 1'b0;
        i_opcode_x87_FIST    = 1'b0;
        i_opcode_x87_FISTP   = 1'b0;
        i_opcode_x87_FINIT   = 1'b0;
        i_opcode_x87_FCLEX   = 1'b0;
        i_opcode_x87_FADD    = 1'b1;
        i_opcode_x87_FMUL    = 1'b0;
        i_opcode_x87_FCOM    = 1'b0;
        i_opcode_x87_FCOMP   = 1'b0;
        i_opcode_x87_FSUB    = 1'b0;
        i_opcode_x87_FSUBR   = 1'b0;
        i_opcode_x87_FDIV    = 1'b0;
        i_opcode_x87_FDIVR   = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH    = 1'b0;
        i_opcode_x87_FST_STi = 1'b0;
        i_op_x87_is_memory   = 1'b0;
        #1;
        if (!o_x87_any || (o_x87_exe_subop !== `EXE_X87_FADD)) begin
            $display("FAIL FADD encode: any=%b subop=%0d", o_x87_any, o_x87_exe_subop);
            $finish(1);
        end

        i_opcode_x87_FADD  = 1'b0;
        i_opcode_x87_FST   = 1'b1;
        i_op_x87_is_memory = 1'b1;
        #1;
        if (!o_x87_any || !o_x87_mem_access || !o_x87_is_store) begin
            $display("FAIL FST memory encode");
            $finish(1);
        end

        i_opcode_x87_FST   = 1'b0;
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
