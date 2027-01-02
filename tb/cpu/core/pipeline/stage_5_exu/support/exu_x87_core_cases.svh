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
//  File        : exu_x87_core_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : exu_x87_core reg-stack FADD/FXCH smoke test
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: exu_x87_core reg-stack FADD/FXCH smoke test.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify x87 core register-stack FADD and FXCH operations
//    - Verify st0/st1 contents and top-of-stack behavior
//  Test Flow:
//    1. Reset the register stack, apply FADD, and check st0
//    2. Apply FXCH and check st0/st1 swap
//    3. Compare packed data
//  Key Checkpoints:
//    - FADD result matches expectations
//    - FXCH correctly swaps the top two stack entries
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"

module exu_x87_core_cases (output logic done);
    initial done = 1'b0;

    logic         clk;
    logic         rst_n;
    logic         valid;
    logic [ 5: 0] subop;
    logic [10: 0] x87_opcode;
    logic cf;
    logic pf;
    logic zf;
    logic [7: 0] tags;
    logic [ 2: 0] sti;
    logic [31: 0] mem_data;
    logic [79: 0] st0;
    logic [79: 0] st1;
    logic [79: 0] st2;
    logic [79: 0] st3;
    logic [79: 0] st4;
    logic [79: 0] st5;
    logic [79: 0] st6;
    logic [79: 0] st7;
    logic [15: 0] fcw;
    logic [15: 0] fsw;
    logic [79: 0] st0_out;
    logic [79: 0] st1_out;
    logic [79: 0] st2_out;
    logic [79: 0] st3_out;
    logic [79: 0] st4_out;
    logic [79: 0] st5_out;
    logic [79: 0] st6_out;
    logic [79: 0] st7_out;
    logic         st0_we;
    logic         st1_we;
    logic [15: 0] fsw_out;
    logic         fsw_we;
    logic         fpu_exception;
    logic         mem_access;
    logic         mem_valid;
    logic         mem_we;
    logic [79: 0] mem_out;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    exu_x87_core_test_adapter dut (
        .i_valid                (valid),
        .i_x87_subop            (subop),
        .i_x87_opcode           (x87_opcode),
        .i_sti_index            (sti),
        .i_cf                   (cf),
        .i_pf                   (pf),
        .i_zf                   (zf),
        .i_mem_data             ({48'd0, mem_data}),
        .i_mem_access           (mem_access),
        .i_mem64                (1'b0),
        .i_integer_mem          (1'b0),
        .i_tags                 (tags),
        .i_st0                  (st0),
        .i_st1                  (st1),
        .i_st2                  (st2),
        .i_st3                  (st3),
        .i_st4                  (st4),
        .i_st5                  (st5),
        .i_st6                  (st6),
        .i_st7                  (st7),
        .i_fcw                  (fcw),
        .i_fsw                  (fsw),
        .i_trans_result         (80'd0),
        .i_trans_aux            (80'd0),
        .i_trans_exceptions     (6'd0),
        .i_trans_range          (1'b0),
        .i_trans_rounded        (1'b0),
        .o_st0                  (st0_out),
        .o_st1                  (st1_out),
        .o_st2                  (st2_out),
        .o_st3                  (st3_out),
        .o_st4                  (st4_out),
        .o_st5                  (st5_out),
        .o_st6                  (st6_out),
        .o_st7                  (st7_out),
        .o_st0_we               (st0_we),
        .o_st1_we               (st1_we),
        .o_st2_we               (),
        .o_st3_we               (),
        .o_st4_we               (),
        .o_st5_we               (),
        .o_st6_we               (),
        .o_st7_we               (),
        .o_fsw                  (fsw_out),
        .o_fsw_we               (fsw_we),
        .o_fcw                  (),
        .o_fcw_we               (),
        .o_stack_push           (),
        .o_stack_pop            (),
        .o_mem_valid            (mem_valid),
        .o_mem_write_enable     (mem_we),
        .o_mem_wdata            (mem_out),
        .o_fpu_exception        (fpu_exception),
        .o_stack_fault_unmasked (),
        .o_store_fault_unmasked (),
        .o_compare_flags_we     (),
        .o_compare_flags        (),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    // Pack a positive finite 80-bit extended value for small integers (exact when power-of-two aligned).
    // Operation:
    //   - Loop while v < 32'h8000_0000 holds, stepping through the operation until completion.
    //   - Drive shift from shift + 1.
    //   - Drive exp from 15'd16383 + 15'(31 - shift).
    //   - Drive pack_int from {1'b0, exp, sig}.
    function automatic logic [79: 0] pack_int(input int unsigned val);
        logic [14: 0] exp;
        logic [63: 0] sig;
        int unsigned  v;
        int           shift;
        begin
            if (val == 0) begin
                pack_int = 80'h0;
            end else begin
                v     = val;
                shift = 0;

                // While block: Repeat the loop body while v < 32'h8000_0000 holds, advancing state each iteration until it fails.
                while (v < 32'h8000_0000) begin
                    v     = v << 1;
                    shift = shift + 1;
                end
                // v now has bit31 set; place as integer bit of 64-bit significand
                sig     = {v, 32'h0};
                exp     = 15'd16383 + 15'(31 - shift);
                pack_int = {1'b0, exp, sig};
            end
        end
    endfunction

    // Exercise x87 stack operations and verify register and status updates.
    // Verification objectives:
    //   - Verify x87 core register-stack FADD and FXCH operations
    //   - Verify st0/st1 contents and top-of-stack behavior
    // Key checkpoints:
    //   - FADD result matches expectations
    //   - FXCH correctly swaps the top two stack entries
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, valid to their programmed values.
    //   - Drive subop from `EXE_X87_NOP.
    //   - Drive sti from 3'd0.
    //   - Drive mem_data from 32'h0.
    //   - Drive fcw from 16'h037F.
    //   - Drive fsw from 16'h0000.
    //   - Drive st0 from pack_int(10).
    //   - Drive st1 from pack_int(32).
    //   - Drive st2 from 80'h0.
    //   - Drive st3 from 80'h0.
    initial begin
        clk      = 1'b0;
        rst_n    = 1'b0;
        valid    = 1'b0;
        x87_opcode = 11'd0;
        {cf, pf, zf} = 3'd0;
        tags = 8'hff;
        mem_access = 1'b0;
        subop    = `EXE_X87_NOP;
        sti      = 3'd0;
        mem_data = 32'h0;
        fcw      = 16'h037F;
        fsw      = 16'h0000;
        st0      = pack_int(10);
        st1      = pack_int(32);
        st2      = 80'h0;
        st3      = 80'h0;
        st4      = 80'h0;
        st5      = 80'h0;
        st6      = 80'h0;
        st7      = 80'h0;
        #4 rst_n = 1'b1;

        @(posedge clk);
        valid = 1'b1;
        subop = `EXE_X87_FADD;
        sti   = 3'd1;
        #1;
        if (st0_out !== pack_int(42)) begin
            $fatal(1, "FAIL FADD result=%h expected=%h", st0_out, pack_int(42));
        end
        if (st0_we) st0 = st0_out;
        if (st1_we) st1 = st1_out;
        @(posedge clk);
        valid = 1'b0;

        @(posedge clk);
        valid = 1'b1;
        subop = `EXE_X87_FXCH;
        sti   = 3'd1;
        #1;
        if ((st0_out !== pack_int(32)) || (st1_out !== pack_int(42))) begin
            $fatal(1, "FAIL FXCH st0=%h st1=%h", st0_out, st1_out);
        end
        if (st0_we) st0 = st0_out;
        if (st1_we) st1 = st1_out;
        @(posedge clk);
        valid = 1'b0;

        valid = 1'b1;
        subop = `EXE_X87_FDIV;
        st0 = pack_int(1);
        st1 = 80'h8000_0000_0000_0000_0000;
        fsw = 16'd0;
        fcw = 16'h037f;
        #1;
        if (!st0_we || st0_out !== 80'hffff_8000_0000_0000_0000 ||
            !fsw_we || !fsw_out[2] || fpu_exception)
            $fatal(1, "FAIL masked FDIV by negative zero result=%h fsw=%h", st0_out, fsw_out);
        fcw[2] = 1'b0;
        #1;
        if (st0_we || !fpu_exception || !fsw_we || (fsw_out & 16'h8084) != 16'h8084)
            $fatal(1, "FAIL unmasked FDIV result_we=%b fsw=%h", st0_we, fsw_out);
        st0 = 80'd0;
        st1 = 80'd0;
        fcw = 16'h037f;
        #1;
        if (!st0_we || st0_out !== 80'hffff_c000_0000_0000_0000 ||
            !fsw_we || !fsw_out[0] || fpu_exception)
            $fatal(1, "FAIL FDIV zero by zero result=%h fsw=%h", st0_out, fsw_out);
        subop = `EXE_X87_FMUL;
        st0 = 80'h8000_0000_0000_0000_0000;
        st1 = pack_int(2);
        #1;
        if (!st0_we || st0_out !== 80'h8000_0000_0000_0000_0000)
            $fatal(1, "FAIL FMUL signed zero result=%h", st0_out);
        subop = `EXE_X87_FADD;
        st0 = 80'd0;
        st1 = 80'h8000_0000_0000_0000_0000;
        #1;
        if (!st0_we || st0_out !== 80'd0)
            $fatal(1, "FAIL FADD signed zero result=%h", st0_out);
        fcw[11: 10] = 2'b01;
        #1;
        if (!st0_we || st0_out !== 80'h8000_0000_0000_0000_0000)
            $fatal(1, "FAIL FADD round-down zero result=%h", st0_out);
        subop = `EXE_X87_FSQRT;
        st0 = 80'h4001_8000_0000_0000_0000;
        fcw = 16'h037f;
        #1;
        if (!st0_we || st0_out !== 80'h4000_8000_0000_0000_0000 || fpu_exception)
            $fatal(1, "FAIL FSQRT result=%h fsw=%h", st0_out, fsw_out);
        subop = `EXE_X87_FRNDINT;
        st0 = 80'h4000_e000_0000_0000_0000;
        #1;
        if (!st0_we || st0_out !== pack_int(4) || !fsw_out[5] || !fsw_out[9])
            $fatal(1, "FAIL FRNDINT result=%h fsw=%h", st0_out, fsw_out);
        mem_access = 1'b1;
        subop = `EXE_X87_FIST;
        st0 = 80'h4000_e000_0000_0000_0000;
        for (int rc = 0; rc < 4; rc++) begin
            fcw[11: 10] = 2'(rc);
            #1;
            if (!mem_valid || !mem_we || mem_out !== ((rc == 0 || rc == 2) ? 80'd4 : 80'd3))
                $fatal(1, "FAIL FIST rounding rc=%0d result=%h", rc, mem_out);
        end
        subop = `EXE_X87_FIST16;
        st0 = 80'h400e_8000_0000_0000_0000;
        #1;
        if (!mem_valid || mem_out !== 80'h0000_8000)
            $fatal(1, "FAIL FIST16 overflow result=%h", mem_out);
        subop = `EXE_X87_FST;
        st0 = 80'h3fff_8000_0080_0000_0000;
        fcw[11: 10] = 2'b00;
        #1;
        if (!mem_valid || mem_out !== 80'h3f80_0000)
            $fatal(1, "FAIL FST nearest-even result=%h", mem_out);
        fcw[11: 10] = 2'b10;
        #1;
        if (!mem_valid || mem_out !== 80'h3f80_0001)
            $fatal(1, "FAIL FST round-up result=%h", mem_out);
        mem_access = 1'b0;
        fsw = 16'd0;
        subop = `EXE_X87_FCMOV;
        sti = 3'd1;
        st0 = pack_int(10);
        st1 = pack_int(32);
        for (int op = 0; op < 8; op++) begin
            x87_opcode = {(op < 4 ? 3'd2 : 3'd3), 3'b110, 2'(op), 3'd1};
            for (int flags = 0; flags < 8; flags++) begin
                logic expected_move;
                {cf, pf, zf} = 3'(flags);
                case (op % 4)
                    0: expected_move = cf;
                    1: expected_move = zf;
                    2: expected_move = cf || zf;
                    default: expected_move = pf;
                endcase
                if (op >= 4) expected_move = !expected_move;
                #1;
                if (st0_we !== expected_move || (expected_move && st0_out !== st1) || fpu_exception)
                    $fatal(1, "FAIL FCMOV op=%0d flags=%b%b%b", op, cf, pf, zf);
            end
        end
        tags = 8'hfd;
        x87_opcode = 11'h2c1;
        {cf, pf, zf} = 3'd0;
        #1;
        if (!st0_we || st0_out !== 80'hffff_c000_0000_0000_0000 || (fsw_out & 16'h0041) != 16'h0041)
            $fatal(1, "FAIL FCMOV empty source fsw=%h", fsw_out);
        tags = 8'hff;
        subop = `EXE_X87_FXAM;
        x87_opcode = 11'h1e5;
        for (int kind = 0; kind < 7; kind++) begin
            logic [2: 0] expected_class;
            case (kind)
                0: begin st0 = 80'hbfff_4000_0000_0000_0000; expected_class = 3'b000; end
                1: begin st0 = 80'hffff_c000_0000_0000_0001; expected_class = 3'b001; end
                2: begin st0 = 80'hbfff_8000_0000_0000_0000; expected_class = 3'b010; end
                3: begin st0 = 80'hffff_8000_0000_0000_0000; expected_class = 3'b011; end
                4: begin st0 = 80'h8000_0000_0000_0000_0000; expected_class = 3'b100; end
                5: begin st0 = 80'hbfff_8000_0000_0000_0000; expected_class = 3'b101; end
                default: begin st0 = 80'h8000_0000_0000_0000_0001; expected_class = 3'b110; end
            endcase
            tags = kind == 5 ? 8'hfe : 8'hff;
            #1;
            if (!fsw_we || {fsw_out[14], fsw_out[10], fsw_out[8]} !== expected_class ||
                !fsw_out[9] || fpu_exception)
                $fatal(1, "FAIL FXAM kind=%0d fsw=%h", kind, fsw_out);
        end
        subop = `EXE_X87_FXTRACT;
        x87_opcode = 11'h1f4;
        tags = 8'h01;
        st0 = 80'hc001_c000_0000_0000_0000;
        #1;
        if (!st0_we || st0_out !== 80'h4000_8000_0000_0000_0000 ||
            st7_out !== 80'hbfff_c000_0000_0000_0000 || fsw_out[13: 11] != 3'd7)
            $fatal(1, "FAIL FXTRACT finite exponent=%h significand=%h fsw=%h", st0_out, st7_out, fsw_out);
        st0 = 80'h8000_0000_0000_0000_0000;
        #1;
        if (st0_out !== 80'hffff_8000_0000_0000_0000 || st7_out !== st0 || !fsw_out[2])
            $fatal(1, "FAIL FXTRACT zero exponent=%h significand=%h fsw=%h", st0_out, st7_out, fsw_out);
        fcw[2] = 1'b0;
        #1;
        if (st0_we || !fpu_exception || fsw_out[13: 11] != 3'd0)
            $fatal(1, "FAIL FXTRACT unmasked zero fsw=%h", fsw_out);
        fcw = 16'h037f;
        $display("PASS exu_x87_core_tb");
        done = 1'b1;
    end

endmodule
