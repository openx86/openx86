// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_x87_alu_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 arithmetic special-value tests
// ============================================================================

`timescale 1ns/1ns
module exu_x87_alu_tb;
    logic add_op;
    logic sub_op;
    logic mul_op;
    logic div_op;
    logic [1: 0] rc;
    logic [1: 0] precision;
    logic [5: 0] exception_mask;
    logic [79: 0] a;
    logic [79: 0] b;
    logic [79: 0] result;
    logic div_zero;
    logic invalid;
    logic [5: 0] exceptions;
    logic rounded_up;
    logic [271: 0] vectors [0: 65535];
    string reference_path;
    int vector_count;

    exu_x87_alu dut (
        .i_op_add     (add_op),
        .i_op_sub     (sub_op),
        .i_op_mul     (mul_op),
        .i_op_div     (div_op),
        .i_round_mode (rc),
        .i_precision  (precision),
        .i_exception_mask (exception_mask),
        .i_st0        (a),
        .i_sti        (b),
        .o_result     (result),
        .o_exceptions (exceptions),
        .o_rounded_up (rounded_up),
        .o_divide_by_zero (div_zero),
        .o_invalid_op (invalid)
    );

    task automatic check(input logic [3: 0] op, input logic [1: 0] mode,
                         input logic [79: 0] lhs, input logic [79: 0] rhs,
                         input logic [79: 0] expected, input logic ze, input logic ie);
        {add_op, sub_op, mul_op, div_op} = op;
        rc = mode;
        a = lhs;
        b = rhs;
        #1;
        if (result !== expected || div_zero !== ze || invalid !== ie)
            $fatal(1, "FAIL x87 op=%b a=%h b=%h result=%h ze=%b ie=%b", op, a, b, result, div_zero, invalid);
    endtask

    initial begin
        precision = 2'b11;
        exception_mask = 6'h3f;
        check(4'b1000, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h4000_8000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b1000, 2'b01, 80'hbfff_8000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h8000_0000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0100, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h7fff_8000_0000_0000_0000,
              80'hffff_8000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0010, 2'b00, 80'h8000_0000_0000_0000_0000, 80'h3fff_8000_0000_0000_0000,
              80'h8000_0000_0000_0000_0000, 1'b0, 1'b0);
        check(4'b0001, 2'b00, 80'h3fff_8000_0000_0000_0000, 80'h8000_0000_0000_0000_0000,
              80'hffff_8000_0000_0000_0000, 1'b1, 1'b0);
        check(4'b0001, 2'b00, 80'd0, 80'd0, 80'hffff_c000_0000_0000_0000, 1'b0, 1'b1);
        check(4'b1000, 2'b00, 80'h7fff_8000_0000_0000_0001, 80'd0,
              80'h7fff_c000_0000_0000_0001, 1'b0, 1'b1);
        exception_mask = 6'h37;
        check(4'b0010, 2'b00, 80'h7ffe_8000_0000_0000_0000, 80'h4000_8000_0000_0000_0000,
              80'h1fff_8000_0000_0000_0000, 1'b0, 1'b0);
        if (exceptions !== 6'h08) $fatal(1, "FAIL unmasked overflow flags=%h", exceptions);
        exception_mask = 6'h2f;
        check(4'b0010, 2'b00, 80'h0001_8000_0000_0000_0000, 80'h3ffe_8000_0000_0000_0000,
              80'h6000_8000_0000_0000_0000, 1'b0, 1'b0);
        if (exceptions !== 6'h10) $fatal(1, "FAIL unmasked underflow flags=%h", exceptions);
        check(4'b0010, 2'b00, 80'h0001_8000_0000_0000_0001, 80'h3ffe_8000_0000_0000_0001,
              80'h6000_8000_0000_0000_0002, 1'b0, 1'b0);
        if (exceptions !== 6'h30) $fatal(1, "FAIL unmasked underflow precision flags=%h", exceptions);
        exception_mask = 6'h3f;
        if (!$value$plusargs("X87_REFERENCE=%s", reference_path))
            reference_path = "tb/cpu/pipeline/stage_5_exu/x87_arithmetic_reference.hex";
        if (!$value$plusargs("X87_COUNT=%d", vector_count))
            vector_count = 3072;
        if (vector_count < 1 || vector_count > 65536)
            $fatal(1, "FAIL invalid x87 vector count");
        $readmemh(reference_path, vectors, 0, vector_count - 1);
        for (int i = 0; i < vector_count; i++) begin
            {add_op, sub_op, mul_op, div_op} = 4'b1000 >> vectors[i][265: 264];
            exception_mask = vectors[i][263] ? vectors[i][271: 266] : 6'h3f;
            precision = vectors[i][259: 258];
            rc = vectors[i][257: 256];
            a = vectors[i][239: 160];
            b = vectors[i][159: 80];
            #1;
            if (result !== vectors[i][79: 0] || exceptions !== vectors[i][245: 240] ||
                rounded_up !== vectors[i][249])
                $fatal(1, "FAIL x87 vector=%0d op=%0d pc=%b rc=%b a=%h b=%h result=%h expected=%h flags=%h expected_flags=%h c1=%b expected_c1=%b",
                       i, vectors[i][265: 264], precision, rc, a, b, result,
                       vectors[i][79: 0], exceptions, vectors[i][245: 240], rounded_up, vectors[i][249]);
        end
        $display("PASS exu_x87_alu_tb");
        $finish;
    end
endmodule
