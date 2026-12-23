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
//  File        : dec_x87_operand_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x87_operand
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x87_operand, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify decode of x87 operand types (memory/register stack, STi, real32/64, int16/64)
//    - Verify each operand-format flag
//  Test Flow:
//    1. Apply vectors with different operand encodings
//    2. Compare o_op_x87_is_memory/is_reg_stack/sti and other flags
//    3. Summarize vector results
//  Key Checkpoints:
//    - Operand-type flags match the encoding
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x87_operand_tb;

    logic i_opcode_x87_FLD_load_real;
    logic i_opcode_x87_FST_store_real;
    logic i_opcode_x87_FSTP_store_pop_real;
    logic i_opcode_x87_FILD_load_int;
    logic i_opcode_x87_FIST_store_int;
    logic i_opcode_x87_FISTP_store_pop_int;
    logic i_opcode_x87_FADD;
    logic i_opcode_x87_FMUL;
    logic i_opcode_x87_FSUB;
    logic i_opcode_x87_FDIV;
    logic i_opcode_x87_FLD_STi;
    logic i_opcode_x87_FXCH;
    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_op_x87_is_memory;
    logic o_op_x87_is_reg_stack;
    logic [ 2: 0] o_op_x87_sti;
    logic o_op_x87_use_st0;
    logic o_op_x87_use_sti;
    logic o_op_x87_mem_real32;
    logic o_op_x87_mem_real64;
    logic o_op_x87_mem_int16;
    logic o_op_x87_mem_int32;
    logic o_op_x87_mem_int64;
    logic o_op_x87_mem_bcd;

    dec_x87_operand u_dut (
        .o_op_x87_is_memory               (o_op_x87_is_memory),
        .o_op_x87_is_reg_stack            (o_op_x87_is_reg_stack),
        .o_op_x87_sti                     (o_op_x87_sti),
        .o_op_x87_use_st0                 (o_op_x87_use_st0),
        .o_op_x87_use_sti                 (o_op_x87_use_sti),
        .o_op_x87_mem_real32              (o_op_x87_mem_real32),
        .o_op_x87_mem_real64              (o_op_x87_mem_real64),
        .o_op_x87_mem_int16               (o_op_x87_mem_int16),
        .o_op_x87_mem_int32               (o_op_x87_mem_int32),
        .o_op_x87_mem_int64               (o_op_x87_mem_int64),
        .o_op_x87_mem_bcd                 (o_op_x87_mem_bcd),
        .i_opcode_x87_FLD_load_real       (i_opcode_x87_FLD_load_real),
        .i_opcode_x87_FST_store_real      (i_opcode_x87_FST_store_real),
        .i_opcode_x87_FSTP_store_pop_real (i_opcode_x87_FSTP_store_pop_real),
        .i_opcode_x87_FILD_load_int       (i_opcode_x87_FILD_load_int),
        .i_opcode_x87_FIST_store_int      (i_opcode_x87_FIST_store_int),
        .i_opcode_x87_FISTP_store_pop_int (i_opcode_x87_FISTP_store_pop_int),
        .i_opcode_x87_FADD                (i_opcode_x87_FADD),
        .i_opcode_x87_FMUL                (i_opcode_x87_FMUL),
        .i_opcode_x87_FSUB                (i_opcode_x87_FSUB),
        .i_opcode_x87_FDIV                (i_opcode_x87_FDIV),
        .i_opcode_x87_FLD_STi             (i_opcode_x87_FLD_STi),
        .i_opcode_x87_FXCH                (i_opcode_x87_FXCH),
        .i_instruction                    (i_instruction)
    );

    // Verify x87 operand classification for register and memory forms.
    // Verification objectives:
    //   - Verify decode of x87 operand types (memory/register stack, STi, real32/64, int16/64)
    //   - Verify each operand-format flag
    // Key checkpoints:
    //   - Operand-type flags match the encoding
    //   - The test ends with PASS
    // Test sequence:
    //   - Drive the stimulus/control signals i_opcode_x87_FST_store_real, i_opcode_x87_FSTP_store_pop_real, i_opcode_x87_FILD_load_int, i_opcode_x87_FIST_store_int, i_opcode_x87_FISTP_store_pop_int, i_opcode_x87_FADD, i_opcode_x87_FMUL, i_opcode_x87_FSUB, i_opcode_x87_FDIV, i_opcode_x87_FLD_STi, i_opcode_x87_FXCH to their programmed values.
    //   - Drive i_instruction[0] from 8'h00.
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[0] from 8'h0F.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'hC0.
    initial begin
        // Default neutral stimulus
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_op_x87_is_memory
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b1) ||
            (o_op_x87_is_reg_stack !== 1'b0) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b0) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b0) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 1 (o_op_x87_is_memory)");
            $finish(1);
        end
        // Vector 2: o_op_x87_is_reg_stack
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b0) ||
            (o_op_x87_is_reg_stack !== 1'b1) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b1) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b0) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 2 (o_op_x87_is_reg_stack)");
            $finish(1);
        end
        // Vector 3: o_op_x87_sti
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hFF;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b0) ||
            (o_op_x87_is_reg_stack !== 1'b1) ||
            (o_op_x87_sti !== 3'd7) ||
            (o_op_x87_use_st0 !== 1'b1) ||
            (o_op_x87_use_sti !== 1'b1) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b0) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 3 (o_op_x87_sti)");
            $finish(1);
        end
        // Vector 4: o_op_x87_mem_real32
        i_opcode_x87_FLD_load_real = 1'b1;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b1) ||
            (o_op_x87_is_reg_stack !== 1'b0) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b0) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b1) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b0) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 4 (o_op_x87_mem_real32)");
            $finish(1);
        end
        // Vector 5: o_op_x87_mem_real64
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b1;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b1) ||
            (o_op_x87_is_reg_stack !== 1'b0) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b0) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b1) ||
            (o_op_x87_mem_int16 !== 1'b0) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 5 (o_op_x87_mem_real64)");
            $finish(1);
        end
        // Vector 6: o_op_x87_mem_int16
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b1;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b0;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b1) ||
            (o_op_x87_is_reg_stack !== 1'b0) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b0) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b1) ||
            (o_op_x87_mem_int32 !== 1'b1) ||
            (o_op_x87_mem_int64 !== 1'b0) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 6 (o_op_x87_mem_int16)");
            $finish(1);
        end
        // Vector 7: o_op_x87_mem_int64
        i_opcode_x87_FLD_load_real = 1'b0;
        i_opcode_x87_FST_store_real = 1'b0;
        i_opcode_x87_FSTP_store_pop_real = 1'b0;
        i_opcode_x87_FILD_load_int = 1'b0;
        i_opcode_x87_FIST_store_int = 1'b0;
        i_opcode_x87_FISTP_store_pop_int = 1'b1;
        i_opcode_x87_FADD = 1'b0;
        i_opcode_x87_FMUL = 1'b0;
        i_opcode_x87_FSUB = 1'b0;
        i_opcode_x87_FDIV = 1'b0;
        i_opcode_x87_FLD_STi = 1'b0;
        i_opcode_x87_FXCH = 1'b0;
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_op_x87_is_memory !== 1'b1) ||
            (o_op_x87_is_reg_stack !== 1'b0) ||
            (o_op_x87_sti !== 3'd0) ||
            (o_op_x87_use_st0 !== 1'b0) ||
            (o_op_x87_use_sti !== 1'b0) ||
            (o_op_x87_mem_real32 !== 1'b0) ||
            (o_op_x87_mem_real64 !== 1'b0) ||
            (o_op_x87_mem_int16 !== 1'b1) ||
            (o_op_x87_mem_int32 !== 1'b0) ||
            (o_op_x87_mem_int64 !== 1'b1) ||
            (o_op_x87_mem_bcd !== 1'b0)
        ) begin
            $display("FAIL dec_x87_operand vector 7 (o_op_x87_mem_int64)");
            $finish(1);
        end
        $display("PASS dec_x87_operand_tb");
        $finish;
    end

endmodule
