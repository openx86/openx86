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
//  File       : exu_x87_alu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 arithmetic special-value tests
// ----------------------------------------------------------------------------
//  Description:
//  x87 arithmetic special-value tests
// ============================================================================

`timescale 1ns/1ns
module exu_x87_alu_tb;
    logic add_op;
    logic sub_op;
    logic mul_op;
    logic div_op;
    logic sqrt_op;
    logic round_op;
    logic rem_op;
    logic nearest_rem;
    logic scale_op;
    logic [3: 0] remainder_cc;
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
    logic [191: 0] unary_vectors [0: 65535];
    string reference_path;
    string unary_path;
    string scale_path;
    int vector_count;
    int unary_count;
    int scale_count;

    exu_x87_alu dut (
        .i_op_add         (add_op),
        .i_op_sub         (sub_op),
        .i_op_mul         (mul_op),
        .i_op_div         (div_op),
        .i_op_sqrt        (sqrt_op),
        .i_op_round       (round_op),
        .i_op_rem         (rem_op),
        .i_rem_nearest    (nearest_rem),
        .i_op_scale       (scale_op),
        .i_round_mode     (rc),
        .i_precision      (precision),
        .i_exception_mask (exception_mask),
        .i_st0            (a),
        .i_sti            (b),
        .o_result         (result),
        .o_exceptions     (exceptions),
        .o_rounded_up     (rounded_up),
        .o_divide_by_zero (div_zero),
        .o_invalid_op     (invalid),
        .o_remainder_cc   (remainder_cc)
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

    task automatic check_scale_vectors(input string path, input int count);
        $readmemh(path, vectors, 0, count - 1);
        for (int i = 0; i < count; i++) begin
            exception_mask = ~vectors[i][271: 266];
            rem_op = vectors[i][265: 264] != 2'd2;
            nearest_rem = vectors[i][265: 264] == 2'd1;
            scale_op = vectors[i][265: 264] == 2'd2;
            precision = vectors[i][259: 258];
            rc = vectors[i][257: 256];
            a = vectors[i][239: 160];
            b = vectors[i][159: 80];
            #1;
            if (exceptions !== vectors[i][245: 240] ||
                ((exceptions[2: 0] & ~exception_mask[2: 0]) == 3'd0 &&
                 (!rem_op || !vectors[i][250]) && result !== vectors[i][79: 0]) ||
                (rem_op && remainder_cc[2] !== vectors[i][250]) ||
                (rem_op && !vectors[i][250] && !exceptions[0] &&
                 remainder_cc !== {vectors[i][254], vectors[i][250: 248]}) ||
                (scale_op && (exceptions[2: 0] & ~exception_mask[2: 0]) == 3'd0 &&
                 rounded_up !== vectors[i][249]))
                $fatal(1, "FAIL x87 scale/rem vector=%0d op=%0d mask=%h a=%h b=%h result=%h expected=%h flags=%h expected_flags=%h cc=%b status=%h c1=%b",
                       i, vectors[i][265: 264], exception_mask, a, b, result, vectors[i][79: 0], exceptions,
                       vectors[i][245: 240], remainder_cc, vectors[i][255: 240], rounded_up);
        end
    endtask

    initial begin
        sqrt_op = 1'b0;
        round_op = 1'b0;
        {rem_op, nearest_rem, scale_op} = 3'd0;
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
            reference_path = "tb/cpu/core/pipeline/stage_5_exu/x87_arithmetic_reference.hex";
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
        {add_op, sub_op, mul_op, div_op} = 4'd0;
        exception_mask = 6'h3f;
        if (!$value$plusargs("X87_UNARY_REFERENCE=%s", unary_path))
            unary_path = "tb/cpu/core/pipeline/stage_5_exu/x87_unary_reference.hex";
        if (!$value$plusargs("X87_UNARY_COUNT=%d", unary_count))
            unary_count = 3072;
        if (unary_count < 1 || unary_count > 65536)
            $fatal(1, "FAIL invalid x87 unary vector count");
        $readmemh(unary_path, unary_vectors, 0, unary_count - 1);
        for (int i = 0; i < unary_count; i++) begin
            sqrt_op = unary_vectors[i][191: 184] == 8'd0;
            round_op = !sqrt_op;
            precision = unary_vectors[i][179: 178];
            rc = unary_vectors[i][177: 176];
            a = unary_vectors[i][159: 80];
            #1;
            if (result !== unary_vectors[i][79: 0] || exceptions !== unary_vectors[i][165: 160] ||
                rounded_up !== unary_vectors[i][169])
                $fatal(1, "FAIL x87 unary vector=%0d sqrt=%b pc=%b rc=%b a=%h result=%h expected=%h flags=%h expected_flags=%h c1=%b expected_c1=%b",
                       i, sqrt_op, precision, rc, a, result, unary_vectors[i][79: 0], exceptions,
                       unary_vectors[i][165: 160], rounded_up, unary_vectors[i][169]);
        end
        {sqrt_op, round_op} = 2'd0;
        if (!$value$plusargs("X87_SCALE_REFERENCE=%s", scale_path))
            scale_path = "tb/cpu/core/pipeline/stage_5_exu/x87_scale_remainder_reference.hex";
        if (!$value$plusargs("X87_SCALE_COUNT=%d", scale_count))
            scale_count = 4608;
        if (scale_count < 1 || scale_count > 65536)
            $fatal(1, "FAIL invalid x87 scale vector count");
        check_scale_vectors(scale_path, scale_count);
        check_scale_vectors("tb/cpu/core/pipeline/stage_5_exu/x87_scale_mask_reference.hex", 5184);
        $display("PASS exu_x87_alu_tb");
        $finish;
    end
endmodule
